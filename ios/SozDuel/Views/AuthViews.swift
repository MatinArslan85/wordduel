import SwiftUI

// MARK: - Log in / Sign up

struct AuthView: View {
    enum Mode: String { case login, signup }
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var mode: Mode = .login
    var allowGuest = false
    var onDone: () -> Void = {}

    @State private var username = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var showPassword = false
    @State private var busy = false
    @State private var errorText: String?
    @FocusState private var focus: Field?
    private enum Field { case user, pass, confirm }

    private var userValid: Bool { username.range(of: "^[a-z0-9_]{3,20}$", options: .regularExpression) != nil }
    private var passValid: Bool { password.count >= 8 && password.count <= 72 }
    private var canSubmit: Bool { userValid && passValid && (mode == .login || confirm == password) && !busy }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    MyTutu(mood: .happy, size: 100).padding(.top, 4)
                    Text(mode == .login ? L("auth.login.title") : L("auth.signup.title")).font(.title.weight(.heavy)).multilineTextAlignment(.center)
                    Text(L("auth.privacy")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)

                    Picker("", selection: $mode) {
                        Text(L("auth.login")).tag(Mode.login)
                        Text(L("auth.signup")).tag(Mode.signup)
                    }.pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 6) {
                        field(icon: "at") {
                            TextField(L("auth.username"), text: $username)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                                .textContentType(.username).keyboardType(.asciiCapable)
                                .focused($focus, equals: .user).submitLabel(.next)
                                .onSubmit { focus = .pass }
                                .onChange(of: username) { _, v in
                                    let f = String(v.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }.prefix(20))
                                    if f != v { username = f }
                                }
                        }
                        if mode == .signup { Text(L("auth.hint.user")).font(.caption).foregroundStyle(userValid || username.isEmpty ? Color.secondary : Color.orange) }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        field(icon: "lock.fill") {
                            Group {
                                if showPassword { TextField(L("auth.password"), text: $password) } else { SecureField(L("auth.password"), text: $password) }
                            }
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .textContentType(mode == .signup ? .newPassword : .password)
                            .focused($focus, equals: .pass).submitLabel(mode == .signup ? .next : .go)
                            .onSubmit { if mode == .signup { focus = .confirm } else if canSubmit { submit() } }
                            Button { showPassword.toggle() } label: { Image(systemName: showPassword ? "eye.slash" : "eye").foregroundStyle(.secondary) }
                                .accessibilityLabel(L("auth.show"))
                        }
                        if mode == .signup { Text(L("auth.hint.pass")).font(.caption).foregroundStyle(passValid || password.isEmpty ? Color.secondary : Color.orange) }
                    }
                    if mode == .signup {
                        field(icon: "lock.rotation") {
                            SecureField(L("auth.confirm"), text: $confirm)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                                .textContentType(.newPassword).focused($focus, equals: .confirm).submitLabel(.go)
                                .onSubmit { if canSubmit { submit() } }
                        }
                        if !confirm.isEmpty && confirm != password { Text(L("auth.err.mismatch")).font(.caption).foregroundStyle(.orange).frame(maxWidth: .infinity, alignment: .leading) }
                    }

                    if let errorText { Text(errorText).font(.footnote.weight(.semibold)).foregroundStyle(.red).multilineTextAlignment(.center) }

                    BigButton(title: busy ? "…" : (mode == .login ? L("auth.login") : L("auth.signup")), icon: busy ? nil : (mode == .login ? "arrow.right.circle.fill" : "person.crop.circle.badge.plus"),
                              tint: .brand, disabled: !canSubmit) { submit() }
                    if allowGuest {
                        Button(L("auth.guest")) { dismiss() }.font(.subheadline.weight(.semibold)).padding(.top, 2)
                    }
                    if !OnlineConfig.isConfigured { Text(L("online.unavailable")).font(.footnote).foregroundStyle(.secondary) }
                }
                .padding(.horizontal, 20).padding(.bottom, 24).contentWidth()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("close")) { dismiss() } } }
            .onChange(of: mode) { _, _ in errorText = nil }
        }
    }

    private func field<C: View>(icon: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(.secondary).frame(width: 22)
            content()
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func submit() {
        focus = nil
        errorText = nil
        busy = true
        let u = username, p = password, m = mode
        Task { @MainActor in
            defer { busy = false }
            do {
                let s = m == .signup ? try await AccountAPI.signup(username: u, password: p) : try await AccountAPI.login(username: u, password: p)
                await store.finishSignIn(s)
                Haptics.success()
                onDone()
                dismiss()
            } catch let e as OnlineError {
                errorText = e.friendly; Haptics.warning()
            } catch {
                errorText = L("auth.err.offline"); Haptics.warning()
            }
        }
    }
}

// MARK: - Account page (profile tab)

struct AccountView: View {
    @Environment(AppStore.self) private var store
    @State private var showAuth = false
    @State private var confirmLogout = false
    @State private var askDelete = false
    @State private var deletePassword = ""
    @State private var deleteError: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Card {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().fill(store.isSignedIn ? Color.brand : Color.gray.opacity(0.35)).frame(width: 56, height: 56)
                            if store.isSignedIn { Text(String(store.data.account.prefix(1)).uppercased()).font(.title2.weight(.heavy)).foregroundStyle(.white) }
                            else { Image(systemName: "person.fill").font(.title2).foregroundStyle(.white) }
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.isSignedIn ? "@" + store.data.account : L("account.guest")).font(.title3.weight(.bold))
                            Text(store.isSignedIn ? L("account.signedIn") : L("account.guest.info")).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                }
                if store.isSignedIn {
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L("account.sync")).font(.headline)
                            if let e = store.syncError { Text(e).font(.footnote).foregroundStyle(.red) }
                            else if let d = store.lastSynced { Text(L("account.synced", d.formatted(date: .omitted, time: .shortened))).font(.footnote).foregroundStyle(.secondary) }
                            else { Text(L("account.sync.info")).font(.footnote).foregroundStyle(.secondary) }
                            BigButton(title: store.syncing ? L("account.syncing") : L("account.syncNow"), icon: "arrow.triangle.2.circlepath", tint: .teal, disabled: store.syncing) {
                                Task { await store.syncNow() }
                            }
                        }
                    }
                    coursesCard
                    BigButton(title: L("account.logout"), icon: "rectangle.portrait.and.arrow.right", tint: .orange, prominent: false) { confirmLogout = true }
                    Button(role: .destructive) { deletePassword = ""; deleteError = nil; askDelete = true } label: {
                        Text(L("account.delete")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                    }.padding(.top, 4)
                } else {
                    BigButton(title: L("auth.login") + " / " + L("auth.signup"), icon: "person.crop.circle.badge.plus") { showAuth = true }
                    Text(L("auth.privacy")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            }
            .padding(16).contentWidth()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("account.title")).navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAuth) { AuthView(mode: .signup).environment(store) }
        .confirmationDialog(L("account.logout.confirm"), isPresented: $confirmLogout, titleVisibility: .visible) {
            Button(L("account.logout"), role: .destructive) { Task { await store.signOut() } }
            Button(L("cancel"), role: .cancel) {}
        } message: { Text(L("account.logout.info")) }
        .alert(L("account.delete"), isPresented: $askDelete) {
            SecureField(L("auth.password"), text: $deletePassword)
            Button(L("account.delete.do"), role: .destructive) {
                let pw = deletePassword
                Task { @MainActor in
                    do { try await store.deleteAccount(password: pw) }
                    catch let e as OnlineError { deleteError = e.friendly } catch { deleteError = L("auth.err.offline") }
                }
            }
            Button(L("cancel"), role: .cancel) {}
        } message: { Text(L("account.delete.info")) }
        .alert(L("account.delete"), isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button(L("ok"), role: .cancel) {}
        } message: { Text(deleteError ?? "") }
    }

    private var coursesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("course.title")).font(.headline)
                ForEach(store.learningCourses) { l in
                    let s = store.courseSummary(l)
                    HStack {
                        Text(l.flag).font(.title3)
                        Text(l.nativeName).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(L("course.words", s.found)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

// MARK: - Learning profiles strip (home)

struct CourseStrip: View {
    @Environment(AppStore.self) private var store
    @State private var showAdd = false

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(store.learningCourses) { l in chip(l) }
                Button { Haptics.tap(); showAdd = true } label: {
                    Image(systemName: "plus").font(.headline.weight(.bold)).foregroundStyle(Color.brand)
                        .frame(width: 44, height: 56)
                        .background(Color.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }.buttonStyle(PressStyle()).accessibilityLabel(L("course.add"))
            }
            .padding(.horizontal, 2).padding(.vertical, 8)
        }
        .scrollClipDisabled()
        .sheet(isPresented: $showAdd) { AddCourseSheet().environment(store).presentationDetents([.medium, .large]) }
    }

    private func chip(_ l: Lang) -> some View {
        let active = l == store.target
        let s = store.courseSummary(l)
        return Button { withAnimation(.spring(duration: 0.3)) { store.switchCourse(l) } } label: {
            HStack(spacing: 10) {
                Text(l.flag).font(.title2)
                VStack(alignment: .leading, spacing: 1) {
                    Text(l.nativeName).font(.subheadline.weight(.bold)).lineLimit(1)
                    HStack(spacing: 4) {
                        Text(L("course.words", s.found)).font(.caption2)
                        if s.due > 0 { Text("· \(s.due) 🔁").font(.caption2.weight(.bold)).foregroundStyle(active ? .white : .red) }
                    }.foregroundStyle(active ? Color.white.opacity(0.85) : Color.secondary)
                }
            }
            .foregroundStyle(active ? Color.white : Color.primary)
            .padding(.horizontal, 14).frame(height: 56)
            .background(active ? AnyShapeStyle(Color.brand.gradient) : AnyShapeStyle(Color(.secondarySystemGroupedBackground)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: active ? Color.brand.opacity(0.3) : .black.opacity(0.04), radius: active ? 8 : 6, y: 3)
        }
        .buttonStyle(PressStyle())
        .contextMenu {
            if store.learningCourses.count > 1 {
                Button(L("course.remove"), systemImage: "minus.circle", role: .destructive) { store.removeCourse(l) }
            }
        }
        .accessibilityLabel(l.nativeName + (active ? ", " + L("course.current") : ""))
    }
}

struct AddCourseSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section { Text(L("course.add.info")).font(.footnote).foregroundStyle(.secondary) }
                Section {
                    ForEach(Lang.allCases.filter { $0 != store.native && !store.learningCourses.contains($0) }) { l in
                        Button { store.addCourse(l); dismiss() } label: {
                            HStack { Text(l.flag).font(.title2); Text(l.nativeName).foregroundStyle(.primary); Spacer(); Image(systemName: "plus.circle.fill").foregroundStyle(Color.brand) }
                        }
                    }
                }
            }
            .navigationTitle(L("course.add")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("close")) { dismiss() } } }
        }
    }
}

/// Guests are invited (once, dismissible) to save their progress with an account.
struct AccountPromo: View {
    @Environment(AppStore.self) private var store
    @AppStorage("hideAccountPromo") private var hidden = false
    @State private var showAuth = false

    var body: some View {
        if OnlineConfig.isConfigured && !store.isSignedIn && !hidden && store.data.settings.onboarded {
            Card {
                HStack(spacing: 12) {
                    Image(systemName: "icloud.and.arrow.up.fill").font(.title2).foregroundStyle(Color.brand)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("promo.title")).font(.subheadline.weight(.bold))
                        Text(L("promo.body")).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 14) {
                            Button(L("auth.signup")) { showAuth = true }.font(.subheadline.weight(.bold))
                            Button(L("promo.later")) { hidden = true }.font(.subheadline).foregroundStyle(.secondary)
                        }.padding(.top, 2)
                    }
                    Spacer(minLength: 0)
                }
            }
            .sheet(isPresented: $showAuth) { AuthView(mode: .signup).environment(store) }
        }
    }
}
