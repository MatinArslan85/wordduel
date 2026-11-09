import SwiftUI

/// Weekly league teaser on the home screen: top 3 of this week plus the player's own place.
struct LeagueCard: View {
    @Environment(AppStore.self) private var store
    var open: () -> Void
    @State private var rows: [WeeklyRow] = []
    @State private var loaded = false

    var body: some View {
        if OnlineConfig.isConfigured {
            Button { Haptics.tap(); open() } label: {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("🏆 " + L("league.title")).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            Text(store.target.flag).font(.title3)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        if !store.joinedLeaderboard {
                            Text(L("league.join")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        } else if rows.isEmpty {
                            Text(loaded ? L("league.empty") : "…").font(.footnote).foregroundStyle(.secondary)
                        } else {
                            ForEach(rows.filter { !store.isBlocked($0.pid) }.prefix(3)) { r in
                                HStack(spacing: 10) {
                                    Text(medal(r.rank)).frame(width: 28)
                                    Text(r.name).font(.subheadline.weight(r.is_me == true ? .heavy : .semibold)).foregroundStyle(.primary).lineLimit(1)
                                    Spacer()
                                    Text(L("n.points", r.total)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                }
                            }
                            if let me = rows.first(where: { $0.is_me == true }), me.rank > 3 {
                                Text(L("league.you", me.rank, me.total)).font(.caption.weight(.semibold)).foregroundStyle(Color.brand)
                            }
                        }
                    }
                }
            }
            .buttonStyle(PressStyle())
            .task(id: "\(store.target.rawValue)-\(store.joinedLeaderboard)") { await load() }
        }
    }

    private func medal(_ r: Int) -> String { r == 1 ? "🥇" : (r == 2 ? "🥈" : (r == 3 ? "🥉" : "\(r)")) }

    private func load() async {
        guard store.joinedLeaderboard else { rows = []; loaded = true; return }
        rows = (try? await Online.weeklyBoard(day: GameEngine.dayNumber(), lang: store.target)) ?? rows
        loaded = true
    }
}

/// Online duels that need attention: someone joined, someone finished, or a result came in.
struct DuelsActivityCard: View {
    @Environment(AppStore.self) private var store
    var open: () -> Void
    @State private var states: [String: DuelState] = [:]

    private var items: [DuelState] { store.data.onlineDuels.prefix(4).compactMap { states[$0] } }

    var body: some View {
        if OnlineConfig.isConfigured && !store.data.onlineDuels.isEmpty && !items.isEmpty {
            Button { Haptics.tap(); open() } label: {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("⚔️ " + L("duels.title")).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            if needsMe > 0 { Chip(text: "\(needsMe)", tint: .red) }
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        ForEach(items) { s in
                            HStack(spacing: 8) {
                                Text(icon(s)).frame(width: 24)
                                Text(line(s)).font(.subheadline).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
            .buttonStyle(PressStyle())
        }
        Color.clear.frame(height: 0).task(id: store.data.onlineDuels.first ?? "") { await refresh() }
    }

    private var needsMe: Int { items.filter { $0.myScore == nil && $0.oppJoined || ($0.myScore == nil && !$0.iAmHost) }.count }

    private func icon(_ s: DuelState) -> String {
        if let o = s.outcome { return o > 0 ? "🏆" : (o == 0 ? "🤝" : "😅") }
        return s.myScore == nil ? "▶️" : "⏳"
    }
    private func line(_ s: DuelState) -> String {
        let opp = s.oppName ?? "?"
        guard s.oppJoined else { return L("online.status.waitJoin") }
        if s.myScore == nil { return L("duels.yourTurn", opp) }
        guard let m = s.myScore, let o = s.oppScore else { return L("duels.waitScore", opp) }
        return L(m > o ? "duels.won" : (m == o ? "duels.draw" : "duels.lost"), opp, m, o)
    }
    private func refresh() async {
        for c in store.data.onlineDuels.prefix(4) {
            if let s = try? await Online.duelState(code: c) { states[c] = s }
        }
    }
}

/// One-tap starters: a quick adaptive game and the category played last.
struct QuickStartRow: View {
    @Environment(AppStore.self) private var store
    var quick: () -> Void
    var last: (WordCategory) -> Void

    var body: some View {
        let cat = WordCategory(rawValue: store.data.lastCategory)
        HStack(spacing: 12) {
            tile(icon: "bolt.fill", tint: .orange, title: L("quick.game"), sub: L("quick.game.sub")) { quick() }
            tile(icon: "arrow.clockwise", tint: .teal, title: cat.map { "\($0.emoji) \($0.title)" } ?? L("quick.last"),
                 sub: cat == nil ? L("quick.last.none") : L("quick.last.sub")) { if let cat { last(cat) } }
                .opacity(cat == nil ? 0.5 : 1).disabled(cat == nil)
        }
    }

    private func tile(icon: String, tint: Color, title: String, sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.headline).foregroundStyle(.white).frame(width: 38, height: 38).background(tint.gradient, in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.subheadline.weight(.bold)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8)
                    Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
        }.buttonStyle(PressStyle())
    }
}

/// Three ways to play the same words: translation (classic), definition in the learned language, and pictures.
struct StylesRow: View {
    @Environment(AppStore.self) private var store
    var start: (ClueStyle) -> Void

    private func count(_ s: ClueStyle) -> Int { WordBank.playable(native: store.native, target: store.target, style: s).count }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(L("styles.title"))
            HStack(spacing: 10) {
                tile("🔤", L("styles.classic"), L("styles.classic.sub"), .brand, .translation)
                tile("📖", L("clue.definition"), L("styles.def.sub"), .teal, .definition)
                tile("🖼️", L("clue.picture"), L("styles.pic.sub"), .pink, .picture)
            }
        }
    }

    private func tile(_ emoji: String, _ title: String, _ sub: String, _ tint: Color, _ style: ClueStyle) -> some View {
        Button { Haptics.tap(); start(style) } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(emoji).font(.title)
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7)
                Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if style != .translation { Text("\(count(style))").font(.caption2.weight(.bold).monospacedDigit()).foregroundStyle(tint) }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }.buttonStyle(PressStyle())
    }
}
