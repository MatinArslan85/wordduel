import SwiftUI

// MARK: - Progress tab

struct ProgressTab: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        let s = store.data.stats
        let acc = s.wordsFound + s.wordsMissed > 0 ? Int(Double(s.wordsFound) / Double(s.wordsFound + s.wordsMissed) * 100) : 0
        ScrollView {
            VStack(spacing: 14) {
                Card {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle().stroke(Color(.tertiarySystemFill), lineWidth: 8)
                            Circle().trim(from: 0, to: store.levelProgress).stroke(Color.brand, style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
                            Text("\(store.level)").font(.title.weight(.heavy))
                        }.frame(width: 76, height: 76)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L("level", store.level)).font(.title3.weight(.bold))
                            Text("\(store.data.xp) XP").font(.subheadline).foregroundStyle(.secondary)
                            Text(L("goal.today") + ": \(min(store.todayCount, store.data.settings.dailyGoal))/\(store.data.settings.dailyGoal)").font(.footnote).foregroundStyle(.green)
                        }
                        Spacer()
                    }
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    tile("🎮", "\(s.gamesPlayed)", L("st.games"))
                    tile("🏆", "\(s.wins)", L("st.wins"))
                    tile("⭐", "\(s.totalPoints)", L("st.points"))
                    tile("🎯", "\(acc)%", L("st.accuracy"))
                    tile("📖", "\(s.wordsFound)", L("st.found"))
                    tile("❌", "\(s.wordsMissed)", L("st.missed"))
                    tile("🔥", "\(s.bestWordStreak)", L("st.streak"))
                    tile("⚡", s.fastestWin == 999 ? "—" : "\(s.fastestWin)s", L("st.fastest"))
                    tile("💨", "\(s.bestSpeed)", L("st.speed"))
                    tile("📅", "\(store.data.daily.best)", L("st.dailyBest"))
                    tile("🦜", "\(s.soloWins)", L("st.tutuWins"))
                    tile("🔋", "\(s.roundsPlayed)", L("st.rounds"))
                }
                NavigationLink { AchievementsView() } label: {
                    HStack {
                        Image(systemName: "trophy.fill").foregroundStyle(Color.orange)
                        Text(L("ach.title")).font(.headline).foregroundStyle(.primary)
                        Spacer()
                        Text("\(store.data.achievements.count)/\(Catalog.achievements.count)").foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .padding(16).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                }.buttonStyle(PressStyle())
            }.padding(16).contentWidth()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("tab.progress"))
    }
    private func tile(_ e: String, _ v: String, _ t: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(e).font(.title2)
            Text(v).font(.title.weight(.heavy).monospacedDigit()).minimumScaleFactor(0.6)
            Text(t).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

struct AchievementsView: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        List {
            ForEach(Catalog.achievements) { a in
                let on = store.data.achievements.contains(a.id)
                HStack(spacing: 14) {
                    Text(a.emoji).font(.title).frame(width: 46, height: 46)
                        .background((on ? Color.orange : Color.gray).opacity(0.18), in: Circle())
                        .grayscale(on ? 0 : 1)
                    VStack(alignment: .leading) {
                        Text(a.title).font(.headline)
                        Text(a.desc).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if on { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
                }
                .opacity(on ? 1 : 0.6)
            }
        }
        .navigationTitle(L("ach.title")).navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Profile tab

struct ProfileTab: View {
    @Environment(AppStore.self) private var store
    @State private var showLang = false
    @State private var showTest = false
    @State private var showHow = false
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    EditableAvatar(size: 96)
                    if store.isSignedIn { Text("@" + store.data.account).font(.headline).foregroundStyle(.secondary) }
                    MyTutu(mood: .happy, size: 96)
                    Text(L("level", store.level)).font(.title2.weight(.heavy))
                    HStack(spacing: 8) {
                        Chip(text: "🪙 \(store.data.coins)", tint: .orange)
                        Chip(text: "🔥 \(store.currentStreak)", tint: .red)
                        Chip(text: "📖 \(store.data.found.count)", tint: .teal)
                    }
                }.padding(.top, 8)
                Button { showLang = true } label: {
                    row("globe", L("lang.title"), "\(store.native.flag) → \(store.target.flag)", .brand)
                }.buttonStyle(PressStyle())
                NavigationLink { AccountView() } label: { row("person.crop.circle.fill", L("account.title"), store.isSignedIn ? "@" + store.data.account : nil, .blue) }.buttonStyle(PressStyle())
                NavigationLink { PremiumView() } label: { row("crown.fill", "Premium", store.isPremium ? "✓" : nil, .yellow) }.buttonStyle(PressStyle())
                NavigationLink { FriendsView() } label: { row("person.2.fill", L("friends.title"), nil, .indigo) }.buttonStyle(PressStyle())
                Button { showTest = true } label: {
                    row("target", L("place.title"), store.data.settings.placement.isEmpty ? nil : store.data.settings.placement, .teal)
                }.buttonStyle(PressStyle())
                NavigationLink { ShopView() } label: { row("bag.fill", L("shop.title"), nil, .pink) }.buttonStyle(PressStyle())
                NavigationLink { TaskEditorView() } label: { row("list.bullet.rectangle.fill", L("tasks.title"), "\(store.data.customTasks.count)", .purple) }.buttonStyle(PressStyle())
                Button { showHow = true } label: { row("questionmark.circle.fill", L("howto.title"), nil, .green) }.buttonStyle(PressStyle())
                NavigationLink { SettingsView() } label: { row("gearshape.fill", L("settings.title"), nil, .gray) }.buttonStyle(PressStyle())
            }.padding(16).contentWidth()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("tab.profile"))
        .sheet(isPresented: $showLang) { LanguageSheet() }
        .fullScreenCover(isPresented: $showHow) { HowToPlayView() }
        .fullScreenCover(isPresented: $showTest) {
            PlacementView(native: store.native, target: store.target) { lvl in store.update { $0.settings.placement = lvl } }
        }
    }
    private func row(_ icon: String, _ title: String, _ detail: String?, _ c: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).foregroundStyle(.white).frame(width: 36, height: 36).background(c.gradient, in: RoundedRectangle(cornerRadius: 10))
            Text(title).font(.headline).foregroundStyle(.primary)
            Spacer()
            if let detail { Text(detail).foregroundStyle(.secondary) }
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .padding(14).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - Shop

struct ShopView: View {
    @Environment(AppStore.self) private var store
    @State private var msg: String?
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                MyTutu(mood: .happy, size: 150)
                Chip(text: "🪙 \(store.data.coins)", tint: .orange)
                powerUps
                section(L("shop.color"), .color)
                section(L("shop.hat"), .hat)
                section(L("shop.face"), .face)
                if let msg { Text(msg).font(.footnote).foregroundStyle(.red) }
            }.padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("shop.title")).navigationBarTitleDisplayMode(.inline)
    }
    private var powerUps: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("shop.powerups")).font(.headline)
            Card {
                HStack(spacing: 12) {
                    Text("❄️").font(.largeTitle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("shop.freeze")).font(.headline)
                        Text(store.isPremium ? L("shop.freeze.premium") : L("shop.freeze.info", store.data.freezes, Catalog.maxFreezes)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !store.isPremium {
                        Button {
                            if store.buyFreeze() { Haptics.success(); msg = nil } else { Haptics.error(); msg = store.data.freezes >= Catalog.maxFreezes ? L("shop.freeze.max") : L("shop.noCoins") }
                        } label: {
                            Text("🪙 \(Catalog.freezePrice)").font(.subheadline.weight(.bold)).padding(.horizontal, 14).padding(.vertical, 8)
                                .background(Color.cyan.opacity(0.18), in: Capsule())
                        }.buttonStyle(PressStyle())
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func equipped(_ s: Skin) -> Bool {
        switch s.kind { case .color: return store.data.color == s.id; case .hat: return store.data.hat == s.id; case .face: return store.data.face == s.id }
    }
    private func section(_ title: String, _ k: SkinKind) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                ForEach(Catalog.skins(k)) { s in
                    let owned = store.data.owned.contains(s.id)
                    Button {
                        if owned { store.equip(s); Haptics.tap(); msg = nil }
                        else if store.buy(s) { store.equip(s); Haptics.success(); msg = nil }
                        else { Haptics.error(); msg = L("shop.noCoins") }
                    } label: {
                        VStack(spacing: 4) {
                            Text(s.emoji).font(.title)
                            Text(s.name).font(.caption.weight(.semibold)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                            Text(equipped(s) ? "✓ " + L("shop.equipped") : (owned ? L("shop.equip") : "🪙 \(s.price)")).font(.caption2).foregroundStyle(equipped(s) ? .green : .secondary)
                        }
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, minHeight: 92).padding(8)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(equipped(s) ? Color.green : .clear, lineWidth: 2))
                    }.buttonStyle(PressStyle())
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Task editor

struct TaskEditorView: View {
    @Environment(AppStore.self) private var store
    @State private var text = ""
    @State private var kind: TaskKind = .truth

    var body: some View {
        List {
            Section(L("tasks.new")) {
                Picker(L("tasks.kind"), selection: $kind) { Text("🗣️ " + TaskKind.truth.title).tag(TaskKind.truth); Text("🔥 " + TaskKind.dare.title).tag(TaskKind.dare) }.pickerStyle(.segmented)
                TextField(L("tasks.placeholder"), text: $text, axis: .vertical).lineLimit(1...4)
                Button(L("tasks.add")) {
                    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return }
                    store.update { $0.customTasks.append(TaskItem(text: t, kind: kind)) }
                    text = ""; Haptics.success()
                }.disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Section(L("tasks.mine", store.data.customTasks.count)) {
                if store.data.customTasks.isEmpty { Text(L("tasks.empty")).font(.footnote).foregroundStyle(.secondary) }
                ForEach(store.data.customTasks) { t in
                    VStack(alignment: .leading) {
                        Text(t.kind.emoji + " " + t.kind.title).font(.caption).foregroundStyle(.secondary)
                        Text(t.text)
                    }
                }
                .onDelete { idx in store.update { $0.customTasks.remove(atOffsets: idx) } }
            }
        }
        .navigationTitle(L("tasks.title")).navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var confirmReset = false

    var body: some View {
        Form {
            Section(L("set.feedback")) {
                Toggle(L("set.sound"), isOn: bind(\.sound))
                Toggle(L("set.haptics"), isOn: bind(\.haptics))
                Toggle(L("set.autoSpeak"), isOn: bind(\.autoSpeak))
            }
            Section(L("set.energy")) {
                Toggle(L("set.energyReminder"), isOn: Binding(
                    get: { store.data.settings.energyReminder },
                    set: { v in store.update { $0.settings.energyReminder = v }; if !v { Notifier.cancelEnergy() } }))
                Stepper(L("set.goal", store.data.settings.dailyGoal), value: bind(\.dailyGoal), in: 1...30)
            }
            Section(L("set.appearance")) {
                Picker(L("set.theme"), selection: bind(\.theme)) { Text(L("set.theme.system")).tag(0); Text(L("set.theme.light")).tag(1); Text(L("set.theme.dark")).tag(2) }.pickerStyle(.segmented)
            }
            Section(L("set.language")) {
                Toggle(L("set.strict"), isOn: bind(\.strictAccents))
                if store.target == .es || store.native == .es {
                    Picker(L("set.spanish"), selection: bind(\.spanishSpain)) { Text(L("set.spanish.latam")).tag(false); Text(L("set.spanish.spain")).tag(true) }.pickerStyle(.segmented)
                }
                if store.target == .az || store.native == .az { Text(L("set.azNote")).font(.footnote).foregroundStyle(.secondary) }
            }
            Section(L("set.privacy")) {
                Toggle(L("set.crash"), isOn: bind(\.sendCrashReports))
                if !store.data.blocked.isEmpty { Button(L("set.unblock", store.data.blocked.count)) { store.unblockAll() } }
                NavigationLink(L("legal.title")) { LegalView() }
            }
            Section(L("set.rules")) {
                Stepper(L("set.rounds", store.data.settings.rounds), value: bind(\.rounds), in: 1...5)
                Stepper(L("set.perPlayer", store.data.settings.perPlayer), value: bind(\.perPlayer), in: 3...10)
                VStack(alignment: .leading) {
                    Text(L("set.time", String(format: "%.2f", store.data.settings.timeScale)))
                    Slider(value: bind(\.timeScale), in: 0.5...2, step: 0.25)
                }
            }
            Section {
                Button(L("set.reset"), role: .destructive) { confirmReset = true }
            }
            Section { Text("WordDuel 2.0 · " + L("set.about", WordBank.all.count, Lang.allCases.count)).font(.footnote).foregroundStyle(.secondary) }
        }
        .navigationTitle(L("settings.title")).navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(L("set.reset.msg"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(L("set.reset.yes"), role: .destructive) { store.resetAll() }
        }
    }

    private func bind<T>(_ kp: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(get: { store.data.settings[keyPath: kp] }, set: { v in store.update { $0.settings[keyPath: kp] = v } })
    }
}
