import SwiftUI

struct PlayTab: View {
    @Environment(AppStore.self) private var store
    @State private var setupMode: GameMode?
    @State private var playing: Wrapper?
    @State private var showDailyDone = false
    @State private var showEnergy = false
    @State private var showLang = false
    @State private var showOnline = false
    @State private var showReview = false
    @State private var showLeague = false
    @State private var router = Router.shared

    private struct Wrapper: Identifiable { let id = UUID(); let cfg: GameConfig }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    topBar
                    CourseStrip()
                    planCard
                    weekCard
                    QuickStartRow(quick: quickGame, last: playCategory)
                    StylesRow { playStyle($0) }
                    wordsCard
                    DuelsActivityCard { open(.online) }
                    LeagueCard { showLeague = true }
                    dailyCard
                    progressRow
                    SectionTitle(L("home.play"))
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach([GameMode.duel, .party, .solo, .speed]) { m in
                            Button { open(m) } label: { modeCard(m) }.buttonStyle(PressStyle())
                        }
                    }
                    Button { open(.online) } label: { onlineCard }.buttonStyle(PressStyle())
                    AccountPromo()
                    Text(L("home.energyHint")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.top, 4)
                }
                .padding(.horizontal, 16).padding(.bottom, 24).contentWidth()
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarHidden(true)
        }
        .fullScreenCover(item: $playing) { w in
            GameFlowView(config: w.cfg, store: store).environment(store).preferredColorScheme(store.scheme)
        }
        .fullScreenCover(isPresented: $showReview) { FlashcardView().environment(store).preferredColorScheme(store.scheme) }
        .sheet(item: $setupMode) { m in
            SetupView(mode: m) { cfg in
                setupMode = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { launch(cfg) }
            }
        }
        .sheet(isPresented: $showOnline) {
            NavigationStack {
                OnlineDuelView { cfg in
                    showOnline = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { launch(cfg) }
                }
            }
        }
        .sheet(isPresented: $showLeague) { NavigationStack { GlobalBoardView().navigationTitle(L("league.title")).navigationBarTitleDisplayMode(.inline) }.environment(store) }
        .sheet(isPresented: $showEnergy) { EnergySheet().presentationDetents([.medium]) }
        .sheet(isPresented: $showLang) { LanguageSheet().presentationDetents([.large]) }
        .onChange(of: router.openDaily) { _, v in if v { router.openDaily = false; open(.daily) } }
        .task { if router.openDaily { router.openDaily = false; open(.daily) } }
        #if DEBUG
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-dbgMode"), i + 1 < args.count, let m = GameMode(rawValue: args[i + 1]) {
                var cfg = GameConfig(mode: m, names: m == .duel ? ["Ann", "Bob"] : (m == .party ? ["A", "B", "C", "D"] : ["Ann"]), native: store.native, target: store.target)
                cfg.rounds = 2; cfg.perPlayer = 2
                if let j = args.firstIndex(of: "-dbgClue"), j + 1 < args.count, let c = ClueStyle(rawValue: args[j + 1]) { cfg.clue = c }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { launch(cfg) }
            }
            if args.contains("-dbgEnergySheet") { showEnergy = true }
            if let i = args.firstIndex(of: "-dbgSetup"), i + 1 < args.count, let m = GameMode(rawValue: args[i + 1]) { setupMode = m }
        }
        #endif
        .alert(L("daily.done.title"), isPresented: $showDailyDone) {
            Button(L("ok"), role: .cancel) {}
        } message: { Text(L("daily.done.msg", store.data.daily.lastShare)) }
    }

    private func quickGame() {
        guard store.canSpendEnergy(for: .solo) else { showEnergy = true; Haptics.warning(); return }
        var cfg = GameConfig(mode: .solo, names: [store.data.settings.names[0].isEmpty ? L("you") : store.data.settings.names[0]], native: store.native, target: store.target)
        cfg.adaptive = true; cfg.strict = store.data.settings.strictAccents
        launch(cfg)
    }
    private func playStyle(_ style: ClueStyle) {
        guard store.canSpendEnergy(for: .solo) else { showEnergy = true; Haptics.warning(); return }
        var cfg = GameConfig(mode: .solo, names: [store.data.settings.names[0].isEmpty ? L("you") : store.data.settings.names[0]], native: store.native, target: store.target)
        cfg.clue = style; cfg.adaptive = true; cfg.strict = store.data.settings.strictAccents
        launch(cfg)
    }
    private func playCategory(_ c: WordCategory) {
        guard store.canSpendEnergy(for: .solo) else { showEnergy = true; Haptics.warning(); return }
        var cfg = GameConfig(mode: .solo, names: [store.data.settings.names[0].isEmpty ? L("you") : store.data.settings.names[0]], native: store.native, target: store.target)
        cfg.category = c; cfg.adaptive = true; cfg.strict = store.data.settings.strictAccents
        launch(cfg)
    }

    private func launch(_ cfg: GameConfig) {
        if let c = cfg.category, cfg.mode != .daily, store.data.lastCategory != c.rawValue { store.update { $0.lastCategory = c.rawValue } }
        guard store.canSpendEnergy(for: cfg.mode) else { showEnergy = true; return }
        if cfg.mode.costsEnergy { store.spendEnergy(); store.recordRound() }
        playing = Wrapper(cfg: cfg)
    }

    private func open(_ m: GameMode) {
        Haptics.tap()
        if m == .daily {
            if store.dailyDoneToday { showDailyDone = true; return }
            var cfg = GameConfig(mode: .daily, names: [store.data.settings.names[0].isEmpty ? L("you") : store.data.settings.names[0]])
            cfg.native = store.native; cfg.target = store.target
            cfg.strict = store.data.settings.strictAccents
            launch(cfg)
        } else if m == .online {
            showOnline = true
        } else if !store.canSpendEnergy(for: m) { showEnergy = true; Haptics.warning() }
        else { setupMode = m }
    }

    // MARK: Today's plan

    private enum NextStep { case daily, review, practice }
    private var nextStep: NextStep {
        if !store.dailyDoneToday { return .daily }
        if !store.dueWords.isEmpty && !store.planReviewDone { return .review }
        return .practice
    }
    private func continuePlan() {
        switch nextStep {
        case .daily: open(.daily)
        case .review: Haptics.tap(); showReview = true
        case .practice:
            guard store.canSpendEnergy(for: .solo) else { showEnergy = true; Haptics.warning(); return }
            var cfg = GameConfig(mode: .solo, names: [store.data.settings.names[0].isEmpty ? L("you") : store.data.settings.names[0]], native: store.native, target: store.target)
            cfg.adaptive = true; cfg.strict = store.data.settings.strictAccents
            launch(cfg)
        }
    }

    private func planStep(_ done: Bool, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").foregroundStyle(done ? Color.green : Color.secondary.opacity(0.5))
            Text(text).font(.subheadline).foregroundStyle(done ? .secondary : .primary).strikethrough(done)
            Spacer(minLength: 0)
        }
    }

    private var planCard: some View {
        let goal = store.data.settings.dailyGoal
        let due = store.dueWords.count
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L("plan.title")).font(.headline)
                    Spacer()
                    Chip(text: "\([store.planDailyDone, store.planReviewDone, store.planGoalDone].filter { $0 }.count)/3", tint: store.planComplete ? .green : .brand)
                }
                VStack(spacing: 8) {
                    planStep(store.planDailyDone, L("plan.s.daily"))
                    planStep(store.planReviewDone, L("plan.s.review", AppStore.planReviewGoal, min(store.reviewsToday, AppStore.planReviewGoal), AppStore.planReviewGoal))
                    planStep(store.planGoalDone, L("plan.s.goal", goal, min(store.todayCount, goal), goal))
                }
                if store.planComplete {
                    if store.planBonusClaimed {
                        Text(L("plan.claimed")).font(.subheadline.weight(.semibold)).foregroundStyle(.green).frame(maxWidth: .infinity)
                    } else {
                        BigButton(title: L("plan.claim", AppStore.planBonusCoins), icon: "gift.fill", tint: .orange) { Haptics.success(); store.claimPlanBonus() }
                    }
                } else {
                    BigButton(title: L("plan.continue"), icon: "play.fill", tint: .brand) { continuePlan() }
                    Text(nextStep == .daily ? L("plan.next.daily") : (nextStep == .review ? L("plan.next.review", due) : L("plan.next.practice")))
                        .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
        }
    }

    // MARK: Week strip and streak

    private var weekCard: some View {
        let streak = store.currentStreak
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("🔥 " + (streak > 0 ? L("streak.days", streak) : L("week.title"))).font(.headline)
                    Spacer()
                    Text(L("week.days", store.activeDaysThisWeek)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                HStack(spacing: 0) {
                    ForEach(Array(store.weekStrip.enumerated()), id: \.offset) { _, d in
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().fill(d.active ? Color.orange : Color(.tertiarySystemFill)).frame(width: 32, height: 32)
                                if d.active { Image(systemName: "flame.fill").font(.caption.weight(.bold)).foregroundStyle(.white) }
                            }
                            .overlay(Circle().stroke(d.isToday ? Color.brand : .clear, lineWidth: 2).padding(-3))
                            Text(d.label).font(.caption2.weight(d.isToday ? .heavy : .regular)).foregroundStyle(d.isToday ? Color.brand : .secondary)
                        }.frame(maxWidth: .infinity)
                    }
                }
                if store.streakAtRisk { Text(L("streak.risk")).font(.caption).foregroundStyle(.secondary) }
                else if streak == 0 { Text(L("streak.start")).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }

    // MARK: My words summary

    private var wordsCard: some View {
        let counts = Mastery.allCases.map { ($0, store.masteryCount($0)) }
        let total = counts.reduce(0) { $0 + $1.1 }
        let due = store.dueWords.count
        return Button { Haptics.tap(); Router.shared.tab = 1 } label: {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L("mw.card.title")).font(.headline).foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    if total == 0 {
                        Text(L("mw.card.none")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                    } else {
                        GeometryReader { g in
                            HStack(spacing: 2) {
                                ForEach(counts, id: \.0.id) { m, n in
                                    if n > 0 { Rectangle().fill(m.color).frame(width: max(4, (g.size.width - 4) * CGFloat(n) / CGFloat(total))) }
                                }
                            }.clipShape(Capsule())
                        }.frame(height: 10)
                        HStack(spacing: 14) {
                            ForEach(counts, id: \.0.id) { m, n in
                                HStack(spacing: 4) { Text(m.emoji).font(.caption); Text("\(n)").font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(.primary) }
                            }
                            Spacer()
                            if due > 0 { Chip(text: L("mw.card.due", due), tint: .red) }
                        }
                    }
                }
            }
        }.buttonStyle(PressStyle())
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { Haptics.tap(); Router.shared.tab = 3 } label: { AvatarView(size: 38) }.buttonStyle(PressStyle())
            Button { showLang = true } label: { LangPair(native: store.native, target: store.target) }.buttonStyle(PressStyle())
                .accessibilityLabel(L("lang.title"))
            Spacer()
            EnergyPill()
            Chip(text: "🪙 \(store.data.coins)", tint: .orange)
        }
        .padding(.top, 8)
    }

    private var dailyCard: some View {
        Button { open(.daily) } label: {
            HStack(spacing: 14) {
                MyTutu(mood: store.dailyDoneToday ? .happy : .normal, size: 76)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("mode.daily")).font(.title3.weight(.heavy)).foregroundStyle(.white)
                    Text(store.dailyDoneToday ? L("daily.comeback") : L("mode.daily.sub")).font(.footnote).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.leading)
                    HStack(spacing: 6) {
                        Chip(text: "🔥 \(store.currentStreak)", tint: .white)
                        if store.streakAtRisk { Chip(text: "❄️ " + L("streak.saved"), tint: .white) }
                        Chip(text: store.dailyDoneToday ? "✓" : L("free"), tint: .white)
                    }
                }
                Spacer()
                Image(systemName: store.dailyDoneToday ? "checkmark.circle.fill" : "chevron.right.circle.fill").font(.title).foregroundStyle(.white.opacity(0.9))
            }
            .padding(16)
            .background(LinearGradient(colors: [Color(hex: 0x7C3AED), Color(hex: 0x4F46E5)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: Color(hex: 0x4F46E5).opacity(0.35), radius: 12, y: 6)
        }.buttonStyle(PressStyle())
    }

    private var progressRow: some View {
        HStack(spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    HStack { Text(L("level", store.level)).font(.subheadline.weight(.bold)); Spacer(); Text("\(store.data.xp) XP").font(.caption).foregroundStyle(.secondary) }
                    ProgressView(value: store.levelProgress).tint(.brand)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    HStack { Text(L("goal.today")).font(.subheadline.weight(.bold)); Spacer(); Text("\(min(store.todayCount, store.data.settings.dailyGoal))/\(store.data.settings.dailyGoal)").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                    ProgressView(value: Double(min(store.todayCount, store.data.settings.dailyGoal)), total: Double(max(1, store.data.settings.dailyGoal))).tint(.green)
                }
            }
        }
    }

    private var onlineCard: some View {
        HStack(spacing: 14) {
            Image(systemName: GameMode.online.symbol).font(.title2.weight(.bold)).foregroundStyle(.white)
                .frame(width: 48, height: 48).background(GameMode.online.color.gradient, in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text(GameMode.online.title).font(.headline).foregroundStyle(.primary)
                Text(GameMode.online.subtitle).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
    }

    private func modeCard(_ m: GameMode) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: m.symbol).font(.title3.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(m.color.gradient, in: RoundedRectangle(cornerRadius: 13))
                Spacer()
                HStack(spacing: 2) { Image(systemName: "bolt.fill").font(.caption2); Text("1").font(.caption.weight(.heavy)) }
                    .foregroundStyle(Color.energy).padding(.horizontal, 8).padding(.vertical, 4).background(Color.energy.opacity(0.15), in: Capsule())
            }
            Text(m.title).font(.headline).foregroundStyle(.primary).multilineTextAlignment(.leading).lineLimit(2).minimumScaleFactor(0.8)
            Text(m.subtitle).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading).lineLimit(3)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
    }
}

// MARK: - Setup

struct SetupView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let mode: GameMode
    var start: (GameConfig) -> Void

    @State private var count: Int
    @State private var names: [String] = []
    @State private var difficulty: Difficulty = .normal
    @State private var category: WordCategory?
    @State private var clue: ClueStyle = .translation
    @State private var pack: TaskPack = .all
    @State private var adaptive = true

    init(mode: GameMode, start: @escaping (GameConfig) -> Void) {
        self.mode = mode; self.start = start
        _count = State(initialValue: mode == .party ? 4 : mode.minPlayers)
    }

    private var single: Bool { mode == .solo || mode == .speed }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack { LangPair(native: store.native, target: store.target); Text(L("setup.course")).font(.footnote).foregroundStyle(.secondary) }
                }
                Section(L("setup.players")) {
                    if mode == .party { Stepper(L("setup.count", count), value: $count, in: 3...6) }
                    ForEach(0..<(single ? 1 : count), id: \.self) { i in
                        HStack {
                            Circle().fill(Color.player(i)).frame(width: 12, height: 12)
                            TextField(single ? L("setup.yourName") : L("setup.player", i + 1), text: nameBinding(i))
                        }
                    }
                }
                Section(L("setup.difficulty")) {
                    Picker(L("setup.difficulty"), selection: $difficulty) { ForEach(Difficulty.allCases) { Text($0.label).tag($0) } }.pickerStyle(.segmented)
                    Text(L("setup.diffInfo", Int(Double(difficulty.time) * store.data.settings.timeScale), difficulty.hintCost)).font(.footnote).foregroundStyle(.secondary)
                }
                Section(L("setup.words")) {
                    Picker(L("setup.category"), selection: $category) {
                        Text("🎲 " + L("setup.all")).tag(WordCategory?.none)
                        ForEach(WordCategory.allCases) { Text($0.emoji + " " + $0.title).tag(WordCategory?.some($0)) }
                    }
                    if let c = category {
                        let have = WordBank.playable(native: store.native, target: store.target).filter { $0.category == c }.count
                        let need = (single ? 1 : count) * store.data.settings.perPlayer
                        if have < need { Text(L("setup.shortCategory", have)).font(.footnote).foregroundStyle(.orange) }
                    }
                    Picker(L("setup.clue"), selection: $clue) {
                        ForEach(ClueStyle.allCases) { Text($0.title).tag($0) }
                    }
                    Text(clue.info).font(.footnote).foregroundStyle(.secondary)
                }
                if mode == .solo || mode == .speed {
                    Section {
                        Toggle("🎯 " + L("adaptive.title"), isOn: $adaptive)
                        Text(L("adaptive.info")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if mode.hasTasks {
                    Section(L("setup.tasks")) {
                        Picker(L("setup.pack"), selection: $pack) { ForEach(TaskPack.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
                    }
                }
                Section {
                    HStack {
                        Image(systemName: "bolt.fill").foregroundStyle(Color.energy)
                        Text(L("setup.cost", mode == .speed ? 1 : 1)).font(.footnote)
                        Spacer()
                        Text("\(store.energy)/\(AppStore.maxEnergy)").font(.footnote.weight(.bold).monospacedDigit())
                    }
                }
            }
            .navigationTitle(mode.title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("close")) { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                BigButton(title: L("setup.start"), icon: "play.fill", tint: mode.color) { go() }
                    .padding(.horizontal, 20).padding(.vertical, 10).background(.bar)
            }
            .onAppear {
                names = store.data.settings.names; adaptive = store.data.settings.adaptive
                if !store.data.settings.placement.isEmpty { difficulty = store.suggestedDifficulty }
            }
        }
        .presentationDetents([.large])
    }

    private func nameBinding(_ i: Int) -> Binding<String> {
        Binding(get: { i < names.count ? names[i] : "" }, set: { if i < names.count { names[i] = $0 } })
    }

    private func go() {
        let n = single ? 1 : count
        let cleaned = (0..<n).map { i -> String in
            let s = (i < names.count ? names[i] : "").trimmingCharacters(in: .whitespaces)
            return s.isEmpty ? (n == 1 ? L("you") : L("setup.player", i + 1)) : s
        }
        store.update { p in for (i, nm) in cleaned.enumerated() where i < p.settings.names.count { p.settings.names[i] = nm } }
        var cfg = GameConfig(mode: mode, names: cleaned, native: store.native, target: store.target, difficulty: difficulty, category: category, clue: clue, pack: pack)
        cfg.rounds = store.data.settings.rounds
        cfg.perPlayer = store.data.settings.perPlayer
        cfg.timeScale = store.data.settings.timeScale
        cfg.adaptive = adaptive
        cfg.strict = store.data.settings.strictAccents
        store.update { $0.settings.adaptive = adaptive }
        start(cfg)
    }
}
