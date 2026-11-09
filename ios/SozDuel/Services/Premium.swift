import SwiftUI
import StoreKit

/// StoreKit 2 subscriptions. Premium = unlimited energy and automatic streak protection.
@Observable @MainActor
final class PremiumStore {
    static let monthly = "com.matinarslan.sozduel.premium.monthly"
    static let yearly = "com.matinarslan.sozduel.premium.yearly"
    static let ids = [monthly, yearly]

    var products: [Product] = []
    var busy = false
    var message: String?
    private weak var store: SozDuel.AppStore?
    private var listener: Task<Void, Never>?

    func start(store: SozDuel.AppStore) {
        self.store = store
        guard listener == nil else { return }
        listener = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let t) = update { await t.finish() }
                await self?.refresh()
            }
        }
        Task { await load(); await refresh() }
    }

    func load() async {
        do { products = try await Product.products(for: Self.ids).sorted { $0.price < $1.price } }
        catch { message = error.localizedDescription }
    }

    func refresh() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-dbgPremium") { return }
        #endif
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, Self.ids.contains(t.productID), t.revocationDate == nil { active = true }
        }
        store?.setPremium(active)
    }

    func buy(_ product: Product) async {
        busy = true; defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let t) = verification { await t.finish(); await refresh(); Haptics.success() }
            case .pending: message = L("premium.pending")
            default: break
            }
        } catch { message = error.localizedDescription }
    }

    func restore() async {
        busy = true; defer { busy = false }
        do { try await StoreKit.AppStore.sync(); await refresh() } catch { message = error.localizedDescription }
    }
}

struct PremiumView: View {
    @Environment(SozDuel.AppStore.self) private var store
    @Environment(PremiumStore.self) private var premium

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                MyTutu(mood: .happy, size: 120)
                Text("WordDuel Premium").font(.title.weight(.heavy))
                if store.isPremium {
                    Chip(text: "✓ " + L("premium.active"), tint: .green)
                }
                Card {
                    VStack(alignment: .leading, spacing: 14) {
                        feature("bolt.fill", .energy, L("premium.f1"))
                        feature("snowflake", .cyan, L("premium.f2"))
                        feature("sparkles", .brand, L("premium.f3"))
                    }
                }
                if !store.isPremium {
                    if premium.products.isEmpty {
                        Text(L("premium.unavailable")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    ForEach(premium.products, id: \.id) { p in
                        Button { Task { await premium.buy(p) } } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.displayName).font(.headline).foregroundStyle(.primary)
                                    if p.id == PremiumStore.yearly { Text(L("premium.bestValue")).font(.caption.weight(.bold)).foregroundStyle(.green) }
                                }
                                Spacer()
                                Text(p.displayPrice).font(.headline.monospacedDigit()).foregroundStyle(Color.brand)
                            }
                            .padding(16)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18).stroke(p.id == PremiumStore.yearly ? Color.brand : .clear, lineWidth: 2))
                        }.buttonStyle(PressStyle()).disabled(premium.busy)
                    }
                    Button(L("premium.restore")) { Task { await premium.restore() } }.font(.subheadline.weight(.semibold))
                }
                if let m = premium.message { Text(m).font(.caption).foregroundStyle(.red) }
                Text(L("premium.legal")).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                LegalLinks()
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Premium").navigationBarTitleDisplayMode(.inline)
    }

    private func feature(_ icon: String, _ c: Color, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(c).frame(width: 34, height: 34).background(c.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
            Text(text).font(.subheadline.weight(.medium))
        }
    }
}
