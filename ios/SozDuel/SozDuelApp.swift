import SwiftUI
import UIKit

@main
struct SozDuelApp: App {
    @State private var store = AppStore()
    @State private var premium = PremiumStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        DuelWatcher.register()
        DiagnosticsCollector.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(premium)
                .task { premium.start(store: store); store.publishSnapshot() }
                .preferredColorScheme(store.scheme)
                .overlay(alignment: .top) {
                    if let t = store.toast {
                        Text(t)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(.thinMaterial, in: Capsule())
                            .shadow(radius: 6)
                            .padding(.top, 8)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .animation(.spring, value: store.toast)
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        Task { await Online.syncTime(); store.publishSnapshot(); if store.isSignedIn { await store.syncPull() } }
                    case .inactive, .background:
                        store.flush()
                        if phase == .background, store.isSignedIn, !store.dirtyCourses.isEmpty { Task { await store.syncPush() } }
                        if phase == .background, !store.data.onlineDuels.isEmpty { DuelWatcher.schedule() }
                    @unknown default: break
                    }
                }
                #if DEBUG
                .task {
                    let a = ProcessInfo.processInfo.arguments
                    if let i = a.firstIndex(of: "-dbgAuth"), i + 1 < a.count {
                        let p = a[i + 1].split(separator: ":").map(String.init)
                        if p.count >= 3 {
                            do {
                                let s = p[0] == "signup" ? try await AccountAPI.signup(username: p[1], password: p[2], email: p.count > 3 ? p[3] : "") : try await AccountAPI.login(username: p[1], password: p[2])
                                await store.finishSignIn(s)
                                if a.contains("-dbgAvatar") {
                                    let img = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 400)).image { c in
                                        UIColor.systemPink.setFill(); c.fill(CGRect(x: 0, y: 0, width: 600, height: 400))
                                        UIColor.white.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 200, y: 100, width: 200, height: 200))
                                    }
                                    let ok = await store.setAvatarPhoto(img.pngData()!)
                                    print("DBGAVATAR set", ok, store.avatarImage != nil)
                                }
                                if a.contains("-dbgAvatarEmoji") { await store.setAvatarEmoji("🦊") }
                                print("DBGAUTH ok", s.username, "courses", store.learningCourses.map(\.rawValue), "err", store.syncError ?? "-")
                            } catch { print("DBGAUTH failed", error.localizedDescription) }
                        }
                    }
                }
                #endif
                .onAppear { DiagnosticsCollector.shared.uploadEnabled = { [store] in store.data.settings.sendCrashReports } }
        }
    }
}
