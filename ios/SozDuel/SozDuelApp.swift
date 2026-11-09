import SwiftUI

@main
struct SozDuelApp: App {
    @State private var store = AppStore()
    @State private var premium = PremiumStore()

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
        }
    }
}
