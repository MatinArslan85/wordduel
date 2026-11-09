import SwiftUI

// MARK: - Join prompt (shared)

/// Explains what is shared and lets the player pick a public nickname. No account, e-mail or real name is needed.
struct JoinPrompt: View {
    @Environment(AppStore.self) private var store
    @State private var name = ""
    @State private var busy = false
    @State private var errorText: String?
    var onJoined: () -> Void = {}

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("🌍 " + L("online.join.title")).font(.headline)
                Text(L("online.join.body")).font(.footnote).foregroundStyle(.secondary)
                TextField(L("online.join.name"), text: $name)
                    .textInputAutocapitalization(.words).autocorrectionDisabled()
                    .padding(10).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                if let errorText { Text(errorText).font(.footnote.weight(.semibold)).foregroundStyle(.red) }
                BigButton(title: L("online.join.button"), icon: "person.badge.plus", tint: .brand,
                          disabled: name.trimmingCharacters(in: .whitespaces).isEmpty || busy) {
                    Task {
                        busy = true; defer { busy = false }
                        do {
                            // The server validates the nickname (profanity filter) before it is kept.
                            try await Online.register(name: String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24)))
                            store.joinLeaderboard(name: name); errorText = nil; onJoined()
                        } catch let e as OnlineError { errorText = e.friendly } catch { errorText = L("online.err.generic") }
                    }
                }
            }
        }
        .onAppear { if name.isEmpty { name = store.data.settings.names[0] } }
    }
}

// MARK: - Global leaderboard

struct GlobalBoardView: View {
    @Environment(AppStore.self) private var store
    @State private var daily: [BoardRow] = []
    @State private var weekly: [WeeklyRow] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var confirmLeave = false

    private var today: Int { GameEngine.dayNumber() }

    var body: some View {
        VStack(spacing: 16) {
            if !OnlineConfig.isConfigured {
                Card { Text(L("online.unavailable")).font(.footnote).foregroundStyle(.secondary) }
            } else if !store.joinedLeaderboard {
                JoinPrompt { Task { await load() } }
            } else {
                header
                if let errorText { Text(errorText).font(.footnote).foregroundStyle(.red) }
                dailyCard
                weeklyCard
                Button(L("online.leave"), role: .destructive) { confirmLeave = true }.font(.footnote)
            }
        }
        .task(id: store.joinedLeaderboard) { await load() }
        .confirmationDialog(L("online.leave.confirm"), isPresented: $confirmLeave, titleVisibility: .visible) {
            Button(L("online.leave"), role: .destructive) { Task { try? await Online.deleteMe(); store.leaveLeaderboard() } }
        }
    }

    private var header: some View {
        HStack {
            Label(store.data.settings.leaderboardName, systemImage: "person.fill").font(.subheadline.weight(.bold))
            Spacer()
            Button { Task { await load() } } label: { Image(systemName: "arrow.clockwise") }.disabled(loading)
        }
    }

    private var dailyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("friends.today", today) + " " + store.target.flag).font(.headline)
                if daily.isEmpty { Text(loading ? "…" : L("friends.empty")).font(.footnote).foregroundStyle(.secondary) }
                ForEach(daily.filter { !store.isBlocked($0.pid) }) { r in
                    HStack(spacing: 10) {
                        Text(medal(r.rank)).frame(width: 30)
                        Text(r.name).fontWeight(r.is_me == true ? .heavy : .semibold).lineLimit(1)
                        if r.is_me == true { Chip(text: L("friends.you"), tint: .brand) }
                        Spacer()
                        Text(r.win ? "✅ \(r.secs)s · 💡\(r.hints)" : "❌").font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                        moderationMenu(pid: r.pid, isMe: r.is_me == true)
                    }
                }
            }
        }
    }

    private var weeklyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("friends.weekly")).font(.headline)
                if weekly.isEmpty { Text(loading ? "…" : L("friends.empty")).font(.footnote).foregroundStyle(.secondary) }
                ForEach(weekly.filter { !store.isBlocked($0.pid) }) { r in
                    HStack(spacing: 10) {
                        Text(medal(r.rank)).frame(width: 30)
                        Text(r.name).fontWeight(r.is_me == true ? .heavy : .semibold).lineLimit(1)
                        if r.is_me == true { Chip(text: L("friends.you"), tint: .brand) }
                        Spacer()
                        Text(L("n.points", r.total)).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                        moderationMenu(pid: r.pid, isMe: r.is_me == true)
                    }
                }
            }
        }
    }

    /// Report or block another player (App Store Guideline 1.2). Three different reporters hide a nickname for everyone.
    @ViewBuilder private func moderationMenu(pid: String?, isMe: Bool) -> some View {
        if let pid, !isMe {
            Menu {
                Button(L("online.report"), systemImage: "flag") { Task { try? await Online.report(player: pid, reason: "board"); store.block(pid); Haptics.success() } }
                Button(L("online.block"), systemImage: "hand.raised", role: .destructive) { store.block(pid); Haptics.tap() }
            } label: { Image(systemName: "ellipsis").foregroundStyle(.secondary).padding(.leading, 6) }
        }
    }

    private func medal(_ rank: Int) -> String { rank == 1 ? "🥇" : (rank == 2 ? "🥈" : (rank == 3 ? "🥉" : "\(rank)")) }

    private func load() async {
        guard OnlineConfig.isConfigured, store.joinedLeaderboard else { return }
        loading = true; defer { loading = false }
        let name = store.data.settings.leaderboardName
        let lang = store.target
        do {
            // Catch up on results that could not be uploaded earlier (the server keeps the first one per day).
            for r in store.data.dailyHistory where r.mine && r.lang == lang.rawValue && r.day >= today - 6 { try? await Online.submitDaily(r, name: name) }
            async let d = Online.dailyBoard(day: today, lang: lang)
            async let w = Online.weeklyBoard(day: today, lang: lang)
            (daily, weekly) = try await (d, w)
            errorText = nil
        } catch let e as OnlineError { errorText = e.friendly } catch { errorText = L("online.err.generic") }
    }
}

// MARK: - Online duel lobby

struct OnlineDuelView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var onStart: (GameConfig) -> Void

    @State private var code = ""
    @State private var created: (code: String, deck: [String])?
    @State private var states: [String: DuelState] = [:]
    @State private var busy = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if !OnlineConfig.isConfigured {
                    Card { Text(L("online.unavailable")).font(.footnote).foregroundStyle(.secondary) }
                } else if !store.joinedLeaderboard {
                    JoinPrompt()
                } else {
                    createCard
                    joinCard
                    if let errorText { Text(errorText).font(.footnote.weight(.semibold)).foregroundStyle(.red).multilineTextAlignment(.center) }
                    myDuels
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("🌐 " + L("mode.online")).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("close")) { dismiss() } } }
        .task { await refreshAll() }
    }

    // MARK: Create

    private var createCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("online.create")).font(.headline)
                Text(L("online.create.body")).font(.footnote).foregroundStyle(.secondary)
                if let c = created {
                    VStack(spacing: 8) {
                        Text(L("online.room")).font(.caption).foregroundStyle(.secondary)
                        Text(c.code).font(.system(size: 40, weight: .heavy, design: .monospaced)).foregroundStyle(Color.brand)
                        ShareLink(item: L("online.share.text", c.code, store.target.flag)) {
                            Label(L("online.share"), systemImage: "square.and.arrow.up").fontWeight(.bold)
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(Color.purple, in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.white)
                        }
                        BigButton(title: L("online.play"), icon: "play.fill", tint: .brand) {
                            start(DuelInfo(code: c.code, lang: store.target.rawValue, deck: c.deck, host_name: nil))
                        }
                    }.frame(maxWidth: .infinity)
                } else {
                    BigButton(title: L("online.create"), icon: "plus.circle.fill", tint: Mode.online.color, disabled: busy) { Task { await create() } }
                }
            }
        }
    }
    private typealias Mode = GameMode

    private func create() async {
        busy = true; defer { busy = false }
        errorText = nil
        let pool = WordBank.playable(native: store.native, target: store.target).filter { Difficulty.normal.levels.contains($0.lengthLevel(store.target)) }
        let deck = pool.shuffled().prefix(7).map(\.id)
        guard deck.count >= 3 else { errorText = L("online.err.generic"); return }
        do {
            let c = try await Online.createDuel(lang: store.target, deck: Array(deck), name: store.data.settings.leaderboardName)
            store.rememberDuel(c)
            created = (c, Array(deck))
            await refreshAll()
        } catch let e as OnlineError { errorText = e.friendly } catch { errorText = L("online.err.generic") }
    }

    // MARK: Join

    private var joinCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("online.joinCode")).font(.headline)
                HStack(spacing: 10) {
                    TextField(L("online.codePlaceholder"), text: $code)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .font(.system(.title3, design: .monospaced).weight(.bold))
                        .padding(10).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                        .onChange(of: code) { _, v in code = String(v.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(6)) }
                    BigButton(title: L("online.join.go"), tint: .brand, disabled: code.count != 6 || busy) { Task { await join(code) } }
                        .frame(width: 120)
                }
            }
        }
    }

    private func join(_ c: String) async {
        busy = true; defer { busy = false }
        errorText = nil
        do {
            let info = try await Online.joinDuel(code: c, name: store.data.settings.leaderboardName)
            store.rememberDuel(info.code)
            start(info)
        } catch let e as OnlineError { errorText = e.friendly } catch { errorText = L("online.err.generic") }
    }

    private func start(_ info: DuelInfo) {
        // A deck from a newer app version may contain words this build does not have: never start a half deck.
        guard WordBank.knows(info.deck) else { errorText = L("online.err.update"); return }
        let target = Lang(rawValue: info.lang) ?? store.target
        guard target != store.native else { errorText = L("online.err.sameLang"); return }
        var cfg = GameConfig(mode: .online, names: [store.data.settings.leaderboardName], native: store.native, target: target, difficulty: .normal)
        cfg.rounds = 1
        cfg.perPlayer = info.deck.count
        cfg.timeScale = store.data.settings.timeScale
        cfg.adaptive = false
        cfg.strict = store.data.settings.strictAccents
        cfg.forcedDeck = info.deck
        cfg.duelCode = info.code
        onStart(cfg)
    }

    // MARK: My duels

    private var myDuels: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("online.mine")).font(.headline)
            if store.data.onlineDuels.isEmpty { Text(L("online.none")).font(.footnote).foregroundStyle(.secondary) }
            ForEach(store.data.onlineDuels, id: \.self) { c in
                Card(padding: 12) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c).font(.system(.subheadline, design: .monospaced).weight(.bold))
                            if let s = states[c] { Text(summary(s)).font(.caption).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        if let s = states[c] {
                            if s.myScore == nil { Button(L("online.play")) { Task { await join(c) } }.font(.subheadline.weight(.bold)) }
                            else if let o = s.outcome { Text(o > 0 ? "🏆" : (o == 0 ? "🤝" : "😅")).font(.title2) }
                            else { Image(systemName: "hourglass").foregroundStyle(.secondary) }
                        }
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summary(_ s: DuelState) -> String {
        let flag = Lang(rawValue: s.lang)?.flag ?? ""
        guard s.oppJoined else { return "\(flag) " + L("online.status.waitJoin") }
        let me = s.myScore.map(String.init) ?? "–", opp = s.oppScore.map(String.init) ?? "–"
        return "\(flag) " + L("online.vs", s.oppName ?? "?") + " · \(me) : \(opp)"
    }

    private func refreshAll() async {
        guard OnlineConfig.isConfigured else { return }
        for c in store.data.onlineDuels where states[c] == nil || states[c]?.finished == false {
            if let s = try? await Online.duelState(code: c) { states[c] = s }
        }
    }
}

// MARK: - Online duel result (match end)

struct OnlineDuelResult: View {
    let code: String
    let score: Int
    let found: Int
    @State private var state: DuelState?
    @State private var errorText: String?

    var body: some View {
        VStack(spacing: 14) {
            Text(L("online.yourScore", score)).font(.system(size: 44, weight: .heavy, design: .rounded))
            Chip(text: "🌐 " + code, tint: .brand)
            if let s = state { resultBody(s) }
            else if let errorText { Text(errorText).font(.footnote).foregroundStyle(.red) }
            else { ProgressView() }
        }
        .task { await run() }
    }

    @ViewBuilder private func resultBody(_ s: DuelState) -> some View {
        if let o = s.outcome {
            Text(o > 0 ? "🏆 " + L("online.won") : (o == 0 ? "🤝 " + L("online.draw") : "😅 " + L("online.lost")))
                .font(.title.weight(.heavy)).multilineTextAlignment(.center)
            Text(L("online.oppScore", s.oppName ?? "?", s.oppScore ?? 0)).font(.headline).foregroundStyle(.secondary)
        } else if !s.oppJoined {
            Text(L("online.status.waitJoin")).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Text(L("online.share.hint", code)).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        } else {
            Label(L("online.status.waitPlay", s.oppName ?? "?"), systemImage: "hourglass").font(.subheadline).foregroundStyle(.secondary)
        }
    }

    /// Submits my score once, then polls for the opponent's result for a couple of minutes.
    private func run() async {
        do { state = try await Online.submitDuel(code: code, score: score, found: found) }
        catch let e as OnlineError { errorText = e.friendly; return } catch { errorText = L("online.err.generic"); return }
        var polls = 0
        while polls < 40, state?.finished == false, !Task.isCancelled {
            try? await Task.sleep(for: .seconds(4))
            if let s = try? await Online.duelState(code: code) { state = s }
            polls += 1
        }
    }
}
