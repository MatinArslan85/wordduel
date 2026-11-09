import SwiftUI
import Combine

struct GameFlowView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var engine: GameEngine
    @State private var confirmExit = false
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(config: GameConfig, store: AppStore) {
        _engine = State(initialValue: GameEngine(config: config, store: store))
    }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()
            VStack(spacing: 0) {
                topBar.contentWidth()
                Group {
                    switch engine.phase {
                    case .ready: ReadyView(engine: engine)
                    case .playing: PlayView(engine: engine)
                    case .result: ResultView(engine: engine)
                    case .roundEnd: RoundEndView(engine: engine)
                    case .matchEnd: MatchEndView(engine: engine, close: { dismiss() })
                    }
                }
                .contentWidth()
                .frame(maxHeight: .infinity)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: engine.phase)
        .onReceive(ticker) { _ in engine.tick() }
        .onDisappear { engine.stop() }
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-dbgBegin"), engine.phase == .ready, !engine.isBotTurn { engine.beginTurn() }
        }
        #endif
        .confirmationDialog(L("exit.title"), isPresented: $confirmExit, titleVisibility: .visible) {
            Button(L("exit.yes"), role: .destructive) {
                if engine.canRefundEnergy { store.refundEnergy() }      // left before the first word: nothing was used
                dismiss()
            }
            Button(L("exit.continue"), role: .cancel) {}
        } message: { Text(L("exit.msg")) }
    }

    private var topBar: some View {
        VStack(spacing: 8) {
            HStack {
                Button { confirmExit = true } label: {
                    Image(systemName: "xmark").font(.headline).padding(10).background(Color(.secondarySystemGroupedBackground), in: Circle())
                }.accessibilityLabel(L("close"))
                Spacer()
                if engine.config.mode == .speed {
                    Chip(text: "⚡ " + L("n.words", engine.speedFound), tint: .orange)
                } else if engine.config.mode == .daily {
                    Chip(text: "📅 #\(engine.dailyNumber)", tint: .purple)
                } else {
                    Chip(text: L("round.of", engine.round, engine.config.rounds) + " · " + engine.difficulty.label, tint: engine.difficulty.color)
                    if engine.phase != .roundEnd && engine.phase != .matchEnd {
                        Chip(text: "\(min(engine.played + 1, engine.totalTurns))/\(engine.totalTurns)")
                    }
                }
                Spacer()
                EnergyPill()
            }
            if engine.players.count > 1 && engine.phase != .matchEnd { Scoreboard(engine: engine) }
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 6)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)     // the HUD must never push the clue off the screen
    }
}

struct Scoreboard: View {
    let engine: GameEngine
    var body: some View {
        if engine.players.count <= 3 {
            HStack(spacing: 8) { ForEach(engine.players) { cell($0) } }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { ForEach(engine.players) { cell($0).frame(minWidth: 78) } }
            }
        }
    }

    private func cell(_ p: PlayerState) -> some View {
        let active = engine.phase != .roundEnd && engine.playerIndex == p.id
        return VStack(spacing: 2) {
            Text(p.name).font(.caption.weight(.bold)).lineLimit(1)
            Text("\(p.score)").font(.title3.weight(.heavy).monospacedDigit())
            Text("🏆 \(p.roundWins)").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.player(p.id).opacity(active ? 0.22 : 0.08), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.player(p.id), lineWidth: active ? 2 : 0))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ready

struct ReadyView: View {
    let engine: GameEngine
    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            switch engine.config.mode {
            case .speed:
                MyTutu(mood: .normal, size: 120)
                Text(L("mode.speed")).font(.largeTitle.weight(.heavy))
                Text(L("ready.speed")).multilineTextAlignment(.center).foregroundStyle(.secondary)
                BigButton(title: L("start"), icon: "bolt.fill", tint: .orange) { engine.beginTurn() }
            case .daily:
                MyTutu(mood: .normal, size: 120)
                Text(L("mode.daily")).font(.largeTitle.weight(.heavy))
                Text(L("ready.daily")).multilineTextAlignment(.center).foregroundStyle(.secondary)
                BigButton(title: L("start"), icon: "play.fill", tint: .purple) { engine.beginTurn() }
            default:
                let p = engine.currentPlayer
                if p.isBot {
                    TutuView(mood: .normal, size: 130, skinColor: "color.blue", hat: "hat.top", face: "face.glasses")
                    Text(L("ready.tutuThinks")).font(.largeTitle.weight(.heavy)).foregroundStyle(Color.player(1))
                    ProgressView()
                } else {
                    MyTutu(mood: .normal, size: 110)
                    Text(p.name).font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundStyle(Color.player(p.id)).minimumScaleFactor(0.5)
                    Text(L("ready.msg.\(engine.played % 3 + 1)", p.name)).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    let mine = engine.log.filter { $0.player == p.id }.count
                    Text(L("ready.info", mine + 1, engine.config.perPlayer, engine.turnSeconds)).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    BigButton(title: L("ready.go"), icon: "play.fill", tint: Color.player(p.id)) { engine.beginTurn() }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Play

struct PlayView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    let engine: GameEngine
    @State private var guess = ""
    @FocusState private var focused: Bool

    var body: some View {
        if let c = engine.cur {
            VStack(spacing: 0) {
            // Pinned: stays visible when the keyboard pushes the clue up.
                        HStack(alignment: .center, spacing: 12) {
                            MyTutu(mood: engine.mood, size: 64)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(engine.config.mode == .speed ? L("play.beFast") : engine.currentPlayer.name)
                                    .font(.headline).foregroundStyle(Color.player(engine.playerIndex))
                                Text(L("play.letters", c.letterCount)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            TimerRing(left: engine.left, total: engine.timeLimit)
                        }
            .padding(.horizontal, 16).padding(.bottom, 6)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            ScrollView {
                VStack(spacing: 16) {
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Chip(text: styleChip(c), tint: .brand)
                                Chip(text: c.word.category.emoji + " " + c.word.category.title)
                                Chip(text: c.word.level, tint: .purple)
                                if store.mastery(c.word) == .hard { Chip(text: "🔁 " + L("adaptive.tag"), tint: .red) }
                            }
                            if c.usesAudio {
                                Button { Speech.shared.say(c.answer, lang: c.target) } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "speaker.wave.3.fill").font(.system(size: 34))
                                        Text(L("audio.tap")).font(.headline)
                                    }
                                    .foregroundStyle(Color.brand).padding(.vertical, 8)
                                }
                            } else if c.usesPicture {
                                Text(c.word.emoji)
                                    .font(.system(size: 92))
                                    .frame(maxWidth: .infinity, minHeight: 110)
                                    .minimumScaleFactor(0.6)
                                    .accessibilityLabel(c.word.clue(c.native))
                            } else if let sentence = c.clozeText {
                                Text(sentence).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                                Text(c.native.flag + " " + c.word.clue(c.native)).font(.subheadline).foregroundStyle(.secondary)
                            } else {
                                Text(c.prompt)
                                    .font(c.usesDefinition ? .title3.weight(.medium) : .system(size: 32, weight: .heavy, design: .rounded))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .minimumScaleFactor(0.7)
                            }
                        }
                    }
                    TilesView(answer: c.answer, lang: c.target, shown: c.shown, hinted: c.hinted)
                        .modifier(Shake(shakes: CGFloat(engine.shakeTick)))
                        .animation(.easeOut(duration: 0.4), value: engine.shakeTick)
                    TextField(L("play.placeholder", c.target.nativeName), text: $guess)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($focused)
                        .font(.title3.weight(.semibold))
                        .padding(14)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                        .onSubmit(submit)
                    if !engine.feedback.isEmpty {
                        Text(engine.feedback).font(.footnote.weight(.semibold)).foregroundStyle(.red)
                    }
                    if let f = engine.speedFlash, engine.config.mode == .speed {
                        Text(f).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).transition(.opacity)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                // Pinned above the keyboard so the main actions are always reachable.
                HStack(spacing: 10) {
                    if engine.config.mode != .speed {
                        compactButton(icon: "lightbulb.fill", label: "−\(engine.difficulty.hintCost)", tint: .orange, disabled: !engine.canHint) { engine.useHint() }
                            .accessibilityLabel(L("play.hint", engine.difficulty.hintCost))
                    }
                    compactButton(icon: "forward.fill", label: nil, tint: .secondary, disabled: false) { guess = ""; engine.giveUp() }
                        .accessibilityLabel(L("play.skip"))
                    BigButton(title: L("play.check"), icon: "checkmark", tint: Color.player(engine.playerIndex), action: submit)
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .background(.bar)
            }
            .onChange(of: scenePhase) { _, p in if p == .active { focused = true } }
            .onAppear { focused = true; guess = ""; if c.usesAudio { Speech.shared.say(c.answer, lang: c.target) } }
            .onChange(of: c.word.id) { _, _ in
                guess = ""; focused = true
                if let n = engine.cur, n.usesAudio { Speech.shared.say(n.answer, lang: n.target) }
            }
            }
        }
    }

    private func compactButton(icon: String, label: String?, tint: Color, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.body.weight(.bold))
                if let label { Text(label).font(.subheadline.weight(.bold)) }
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 16).frame(height: 50)
            .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .disabled(disabled).opacity(disabled ? 0.4 : 1)
    }

    private func styleChip(_ c: Current) -> String {
        switch c.style {
        case .definition: return "📖 " + L("clue.definition")
        case .picture: return "🖼️ " + L("clue.picture")
        case .cloze: return "🧩 " + L("clue.cloze")
        case .audio: return "🎧 " + L("clue.audio")
        case .translation: return "\(c.native.flag) → \(c.target.flag)"
        }
    }

    private func submit() {
        engine.submit(guess)
        if engine.phase == .playing && engine.feedback.isEmpty { guess = "" }
        focused = true
    }
}

// MARK: - Result

struct ResultView: View {
    @Environment(AppStore.self) private var store
    let engine: GameEngine
    var body: some View {
        if let r = engine.result {
            let isBot = engine.players[r.player].isBot
            ScrollView {
                VStack(spacing: 14) {
                    if isBot { TutuView(mood: r.win ? .happy : .sad, size: 110, skinColor: "color.blue", hat: "hat.top", face: "face.glasses") }
                    else { MyTutu(mood: r.win ? .happy : .sad, size: 110) }
                    Text(isBot ? (r.win ? L("result.tutuFound") : L("result.tutuMissed")) : r.say).font(.headline).multilineTextAlignment(.center)
                    Chip(text: r.win ? L("result.found", r.secs) : (r.why == .time ? L("result.timeUp") : L("result.skipped")), tint: r.win ? .green : .red)
                    TilesView(answer: r.answer, lang: r.target, mode: r.win ? .win : .lose)
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(engine.native.flag + " ").font(.title3) + Text(r.word.clue(engine.native)).font(.title3.bold())
                                Spacer()
                                ReportWordButton(word: r.word, lang: r.target)
                                SpeakButton(text: r.answer, lang: r.target)
                            }
                            Text("\(L(r.word.posKey)) · \(r.word.level) · \(r.word.category.title)").font(.caption).foregroundStyle(.secondary)
                            if let sent = r.word.sentence(r.target) {
                                Text("“\(sent)”").italic().font(.callout)
                                if r.target != engine.native, let tr = r.word.sentence(engine.native) {
                                    Text(tr).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            PronounceButton(word: r.word, lang: r.target).frame(maxWidth: .infinity)
                        }
                    }
                    Text("+\(r.pts)").font(.system(size: 54, weight: .heavy, design: .rounded)).foregroundStyle(Color.player(r.player))
                    Text(r.win ? (r.hints > 0 ? L("result.hints", r.hints, r.hints * engine.difficulty.hintCost) : L("result.greatSpeed")) : L("result.noPoints"))
                        .font(.subheadline).foregroundStyle(.secondary)
                    BigButton(title: engine.config.mode == .daily ? L("result.final") : (engine.played >= engine.totalTurns ? L("result.roundSummary") : L("result.continue")), tint: Color.player(r.player)) { engine.next() }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            }
            .onAppear {
                if store.data.settings.autoSpeak { Speech.shared.say(r.answer, lang: r.target) }
            }
        }
    }
}

// MARK: - Round end

struct RoundEndView: View {
    @Environment(AppStore.self) private var store
    let engine: GameEngine
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                MyTutu(mood: .happy, size: 90)
                Text(L("round.ended", engine.round)).font(.title2.weight(.heavy))
                if let w = engine.roundWinner {
                    Text("🏆 " + L("round.winner", engine.players[w].name)).font(.title.weight(.heavy)).foregroundStyle(Color.player(w)).multilineTextAlignment(.center)
                } else { Text(L("round.tie")).font(.title.weight(.heavy)) }

                Card {
                    VStack(spacing: 8) {
                        ForEach(engine.players.sorted { $0.score > $1.score }) { p in
                            HStack {
                                Circle().fill(Color.player(p.id)).frame(width: 10, height: 10)
                                Text(p.name).fontWeight(.semibold)
                                Spacer()
                                Text("\(p.score)").font(.headline.monospacedDigit())
                            }
                        }
                        Divider()
                        ForEach(engine.log) { l in
                            HStack {
                                Circle().fill(Color.player(l.player)).frame(width: 6, height: 6)
                                Text("\(engine.players[l.player].name) · ").font(.caption).foregroundStyle(.secondary)
                                + Text(l.word.capitalized).font(.caption.bold())
                                Spacer()
                                Text("\(l.pts)").font(.caption.monospacedDigit())
                            }
                        }
                    }
                }

                if engine.needsTasks { TaskPicker(engine: engine) }

                if !engine.isLastRound {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        let st = store.energyState(at: ctx.date)
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill").foregroundStyle(Color.energy)
                            Text(st.count >= 1 ? L("round.nextCost") : L("round.noEnergy", formatCountdown(st.nextIn ?? 0)))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                BigButton(title: engine.isLastRound ? L("round.final") : L("round.next"),
                          tint: .brand,
                          disabled: engine.needsTasks && !engine.tdPicked) { engine.nextRound() }
            }
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
    }
}

struct TaskPicker: View {
    let engine: GameEngine
    var body: some View {
        let l = engine.players[engine.loser]
        Card {
            VStack(spacing: 12) {
                if let text = engine.taskText, let kind = engine.taskKind {
                    Text(kind.emoji + " " + kind.title).font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    Text(text).font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                    Text(L("td.for", l.name)).font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text(engine.tie ? L("td.draw", l.name) : L("td.choose", l.name)).font(.headline).multilineTextAlignment(.center)
                    let rule = engine.allowedTD(engine.loser)
                    HStack(spacing: 12) {
                        taskButton(.truth, enabled: rule.truth, lock: rule.lock)
                        taskButton(.dare, enabled: rule.dare, lock: rule.lock)
                    }
                    if !rule.note.isEmpty { Text(rule.note).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
    private func taskButton(_ k: TaskKind, enabled: Bool, lock: String) -> some View {
        Button { engine.pickTask(k) } label: {
            VStack(spacing: 4) {
                Text(k.emoji).font(.largeTitle)
                Text(k.title).font(.headline)
                Text(enabled ? k.subtitle : "🔒 \(lock)").font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Color.brand.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled).opacity(enabled ? 1 : 0.4)
    }
}

// MARK: - Match end

struct MatchEndView: View {
    @Environment(AppStore.self) private var store
    @State private var showFriends = false
    let engine: GameEngine
    let close: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                MyTutu(mood: engine.mood, size: 110)
                switch engine.config.mode {
                case .speed: speed
                case .daily: daily
                case .online: OnlineDuelResult(code: engine.config.duelCode ?? "", score: engine.onlineScore, found: engine.onlineFound)
                default: versus
                }
                if engine.stoppedForEnergy { energyBanner }
                if engine.coinsEarned > 0 { Chip(text: L("end.coins", engine.coinsEarned), tint: .orange) }
                learnedSummary
                BigButton(title: L("end.home"), icon: "house.fill", tint: .brand, action: close)
            }
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
        .sheet(isPresented: $showFriends) { NavigationStack { FriendsView() }.environment(store) }
    }

    private var energyBanner: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Label(L("end.noEnergy"), systemImage: "bolt.slash.fill").font(.headline).foregroundStyle(Color.energy)
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let st = store.energyState(at: ctx.date)
                    Text(L("energy.next", formatCountdown(st.nextIn ?? 0))).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private var speed: some View {
        Text("⚡ " + L("n.words", engine.speedFound)).font(.system(size: 50, weight: .heavy, design: .rounded))
        let best = store.data.stats.bestSpeed
        Text(engine.speedFound >= best && engine.speedFound > 0 ? L("end.newRecord") : L("end.record", best)).font(.headline).foregroundStyle(.secondary)
        Text(L("end.skippedN", engine.speedSkipped)).font(.subheadline).foregroundStyle(.secondary)
    }

    @ViewBuilder private var daily: some View {
        Text(engine.dailyWon ? L("daily.won") : L("daily.lost")).font(.title.weight(.heavy)).multilineTextAlignment(.center)
        Text(L("daily.streak", store.currentStreak, store.data.daily.best)).font(.headline).foregroundStyle(.secondary)
        Card { Text(engine.shareText).font(.system(.body, design: .monospaced)) }
        ShareLink(item: engine.shareText) {
            Label(L("share"), systemImage: "square.and.arrow.up").fontWeight(.bold)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(Color.purple, in: RoundedRectangle(cornerRadius: 16)).foregroundStyle(.white)
        }
        BigButton(title: "🤝 " + L("friends.compare"), tint: .purple, prominent: false) { showFriends = true }
    }

    @ViewBuilder private var versus: some View {
        if let w = engine.matchWinner {
            Text("🏆 " + L("end.wins", engine.players[w].name)).font(.title.weight(.heavy)).foregroundStyle(Color.player(w)).multilineTextAlignment(.center)
        } else { Text(L("end.draw")).font(.title.weight(.heavy)) }
        Card {
            VStack(spacing: 8) {
                ForEach(engine.players.sorted { ($0.roundWins, $0.total) > ($1.roundWins, $1.total) }) { p in
                    HStack {
                        Circle().fill(Color.player(p.id)).frame(width: 10, height: 10)
                        Text(p.name).fontWeight(.semibold)
                        Spacer()
                        Text("🏆 \(p.roundWins) · \(L("n.points", p.total))").font(.subheadline.monospacedDigit())
                    }
                }
            }
        }
    }

    @ViewBuilder private var learnedSummary: some View {
        if !engine.wordsMissedThisGame.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text("📖 " + L("end.saved")).font(.headline)
                    ForEach(Array(Set(engine.wordsMissedThisGame.map(\.id))).sorted(), id: \.self) { id in
                        if let w = WordBank.word(id: id) {
                            HStack {
                                Text(w.answer(engine.target)).bold(); Text("— \(w.clue(engine.native))").foregroundStyle(.secondary); Spacer()
                                SpeakButton(text: w.answer(engine.target), lang: engine.target)
                            }.font(.subheadline)
                        }
                    }
                }
            }
        }
    }
}
