import SwiftUI

/// Five short cards that explain the game. Shown once after onboarding and from Profile.
struct HowToPlayView: View {
    @Environment(\.dismiss) private var dismiss
    var onDone: () -> Void = {}
    @State private var page = 0
    private let pages: [(String, String)] = [("🔤", "1"), ("💡", "2"), ("⚡", "3"), ("🎮", "4"), ("📚", "5")]

    var body: some View {
        VStack(spacing: 16) {
            TabView(selection: $page) {
                ForEach(Array(pages.enumerated()), id: \.offset) { i, p in
                    VStack(spacing: 16) {
                        Spacer(minLength: 0)
                        Text(p.0).font(.system(size: 80))
                        Text(L("howto.\(p.1).t")).font(.title.weight(.heavy)).multilineTextAlignment(.center)
                        Text(L("howto.\(p.1).b")).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 28).contentWidth(560)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            BigButton(title: page == pages.count - 1 ? L("howto.done") : L("next"), icon: page == pages.count - 1 ? "checkmark" : nil) {
                if page == pages.count - 1 { onDone(); dismiss() } else { withAnimation { page += 1 } }
            }
            .padding(.horizontal, 24).contentWidth(560)
            Button(L("howto.skip")) { onDone(); dismiss() }.font(.footnote).padding(.bottom, 8)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}
