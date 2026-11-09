import SwiftUI

struct RootView: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        Group {
            if store.data.settings.onboarded { MainTabView() } else { OnboardingView() }
        }
        .tint(.brand)
        .id(store.data.settings.native)   // rebuild UI when the interface language changes
        .animation(.easeInOut, value: store.data.settings.onboarded)
    }
}

struct MainTabView: View {
    #if DEBUG
    private static var dbg: [String] = ProcessInfo.processInfo.arguments
    @State private var selection: Int = {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-dbgTab"), i + 1 < a.count, let n = Int(a[i + 1]) { return n }
        return a.contains("-dbgLearn") ? 1 : 0
    }()
    @State private var dbgSheet: String? = {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-dbgSheet"), i + 1 < a.count { return a[i + 1] }
        return nil
    }()
    #else
    @State private var selection = 0
    #endif
    @Environment(AppStore.self) private var store
    var body: some View {
        tabs
            .onChange(of: Router.shared.tab) { _, t in if let t { selection = t; Router.shared.tab = nil } }
            .fullScreenCover(isPresented: Binding(get: { !store.data.settings.tutorialSeen }, set: { _ in })) {
                HowToPlayView { store.update { $0.settings.tutorialSeen = true } }
            }
        #if DEBUG
            .fullScreenCover(item: Binding(get: { dbgSheet.map { DbgItem(id: $0) } }, set: { if $0 == nil { dbgSheet = nil } })) { item in
                NavigationStack {
                    switch item.id {
                    case "friends": FriendsView()
                    case "premium": PremiumView()
                    case "auth": AuthView(mode: .signup, allowGuest: true)
                    case "authlogin": AuthView(mode: .login)
                    case "account": AccountView()
                    case "shop": ShopView()
                    case "online": OnlineDuelView { _ in }
                    case "placement": PlacementView(native: store.native, target: store.target) { _ in }
                    default: EmptyView()
                    }
                }.environment(store)
            }
        #endif
    }
    #if DEBUG
    private struct DbgItem: Identifiable { let id: String }
    #endif

    private var tabs: some View {
        TabView(selection: $selection) {
            PlayTab().tabItem { Label(L("tab.play"), systemImage: "gamecontroller.fill") }.tag(0)
            NavigationStack { LearnView() }.tabItem { Label(L("tab.learn"), systemImage: "book.fill") }.tag(1)
            NavigationStack { ProgressTab() }.tabItem { Label(L("tab.progress"), systemImage: "chart.line.uptrend.xyaxis") }.tag(2)
            NavigationStack { ProfileTab() }.tabItem { Label(L("tab.profile"), systemImage: "person.crop.circle.fill") }.tag(3)
        }
    }
}

// MARK: - Onboarding

struct OnboardingView: View {
    @Environment(AppStore.self) private var store
    @State private var step = 0
    @State private var showTest = false
    @State private var showAuth = false
    @State private var native: Lang = Lang.device
    @State private var target: Lang = Lang.device == .en ? .es : .en

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.brand.opacity(0.18), Color(.systemBackground)], startPoint: .top, endPoint: .center).ignoresSafeArea()
            VStack(spacing: 20) {
                HStack(spacing: 6) {
                    ForEach(0..<4, id: \.self) { i in
                        Capsule().fill(i <= step ? Color.brand : Color(.tertiarySystemFill)).frame(height: 5)
                    }
                }.padding(.top, 8)
                Group {
                    switch step {
                    case 0: welcome
                    case 1: picker(title: L("onb.native"), selection: $native, exclude: nil)
                    case 2: picker(title: L("onb.target"), selection: $target, exclude: native)
                    default: placementIntro
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                if step < 3 {
                    HStack(spacing: 12) {
                        if step > 0 { BigButton(title: L("back"), tint: .brand, prominent: false) { withAnimation { step -= 1 } } }
                        BigButton(title: L("next")) { advance() }
                    }
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 16)
        }
        .environment(\.layoutDirection, .leftToRight)
        .onAppear { L10n.lang = native }
        .fullScreenCover(isPresented: $showTest) {
            PlacementView(native: native, target: target) { finalize($0) }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
    }

    private var welcome: some View {
        VStack(spacing: 18) {
            Spacer()
            MyTutu(mood: .happy, size: 170)
            Text("WordDuel").font(.system(size: 42, weight: .heavy, design: .rounded))
            Text(L("onb.tagline")).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 12) {
                feature("bolt.fill", L("onb.f1"), .energy)
                feature("globe", L("onb.f2"), .brand)
                feature("person.2.fill", L("onb.f3"), .pink)
            }.padding(.top, 8)
            Spacer()
            if OnlineConfig.isConfigured {
                Button { showAuth = true } label: { Text(L("onb.haveAccount")).font(.subheadline.weight(.semibold)) }
            }
        }
        .sheet(isPresented: $showAuth) { AuthView(mode: .login, allowGuest: true).environment(store) }
    }

    private func feature(_ icon: String, _ text: String, _ c: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(c).frame(width: 36, height: 36).background(c.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
            Text(text).font(.subheadline.weight(.medium))
        }
    }

    private func picker(title: String, selection: Binding<Lang>, exclude: Lang?) -> some View {
        VStack(spacing: 14) {
            Text(title).font(.title.weight(.heavy)).multilineTextAlignment(.center).padding(.top, 12)
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Lang.allCases.filter { $0 != exclude }) { l in
                        Button {
                            Haptics.tick(); selection.wrappedValue = l
                            if exclude == nil { L10n.lang = l }
                        } label: {
                            HStack(spacing: 14) {
                                Text(l.flag).font(.largeTitle)
                                Text(l.nativeName).font(.headline).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: selection.wrappedValue == l ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selection.wrappedValue == l ? Color.brand : Color(.tertiaryLabel)).font(.title3)
                            }
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(selection.wrappedValue == l ? Color.brand : .clear, lineWidth: 2))
                        }.buttonStyle(PressStyle())
                    }
                }
            }
        }
    }

    private var placementIntro: some View {
        VStack(spacing: 16) {
            Spacer()
            Text("🎯").font(.system(size: 64))
            Text(L("place.title")).font(.title.weight(.heavy)).multilineTextAlignment(.center)
            Text(L("place.intro")).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer()
            BigButton(title: L("place.take"), icon: "play.fill") { showTest = true }
            BigButton(title: L("place.skip"), tint: .brand, prominent: false) { finalize("") }
        }
    }

    private func advance() {
        if step == 1, target == native { target = native == .en ? .es : .en }
        if step < 3 { withAnimation { step += 1 } }
    }

    private func finalize(_ level: String) {
        store.update { $0.settings.native = native; $0.settings.target = target; $0.settings.placement = level; $0.settings.onboarded = true; if !$0.courses.contains(target.rawValue) { $0.courses.append(target.rawValue) } }
        Haptics.success()
        Notifier.requestPermission()
    }
}

// MARK: - Language picker (course switcher)

struct LanguageSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var native: Lang = .en
    @State private var target: Lang = .es

    var body: some View {
        NavigationStack {
            Form {
                Section(L("lang.native")) {
                    Picker(L("lang.native"), selection: $native) {
                        ForEach(Lang.allCases) { Text("\($0.flag) \($0.nativeName)").tag($0) }
                    }.pickerStyle(.inline).labelsHidden()
                }
                Section(L("lang.target")) {
                    Picker(L("lang.target"), selection: $target) {
                        ForEach(Lang.allCases.filter { $0 != native }) { Text("\($0.flag) \($0.nativeName)").tag($0) }
                    }.pickerStyle(.inline).labelsHidden()
                }
            }
            .navigationTitle(L("lang.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("close")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("save")) { store.setLanguages(native: native, target: target); dismiss() }
                }
            }
            .onAppear { native = store.native; target = store.target }
            .onChange(of: native) { _, n in if target == n { target = n == .en ? .es : .en } }
        }
    }
}
