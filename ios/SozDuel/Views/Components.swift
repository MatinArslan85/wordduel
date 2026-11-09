import SwiftUI

// MARK: - Buttons & surfaces

struct BigButton: View {
    var title: String
    var icon: String? = nil
    var tint: Color = .brand
    var prominent = true
    var disabled = false
    var action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.body.weight(.bold)) }
                Text(title).fontWeight(.bold).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .foregroundStyle(prominent ? Color.white : tint)
            .background {
                if prominent {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(LinearGradient(colors: [tint, tint.opacity(0.82)], startPoint: .top, endPoint: .bottom))
                        .shadow(color: tint.opacity(0.35), radius: 8, y: 4)
                } else {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(tint.opacity(0.13))
                }
            }
        }
        .buttonStyle(PressStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
    }
}

struct Chip: View {
    var text: String
    var tint: Color = .secondary
    var body: some View {
        Text(text)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }
}

struct SectionTitle: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        Text(text).font(.title3.weight(.bold)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
    }
}

// MARK: - Tiles & timer

/// Letter tiles for the word being guessed. Spaces are rendered as gaps.
struct TilesView: View {
    enum Mode { case play, win, lose }
    let answer: String
    var lang: Lang = .en
    var shown: Set<Int> = []
    var hinted: Set<Int> = []
    var mode: Mode = .play

    var body: some View {
        let chars = Array(answer)
        HStack(spacing: chars.count > 9 ? 4 : 6) {
            ForEach(chars.indices, id: \.self) { i in
                let ch = chars[i]
                if ch.isLetter || ch.isNumber {
                    let vis = mode != .play || shown.contains(i) || hinted.contains(i)
                    let bg: Color = {
                        switch mode {
                        case .win: return .green
                        case .lose: return .red.opacity(0.85)
                        case .play: return hinted.contains(i) ? .orange : (shown.contains(i) ? .brand : Color(.tertiarySystemFill))
                        }
                    }()
                    Text(vis ? String(ch).uppercased(with: lang.locale) : "")
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(.white)
                        .frame(maxWidth: 46)
                        .frame(height: 52)
                        .background(bg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .animation(.spring(response: 0.3).delay(mode == .play ? 0 : Double(i) * 0.04), value: vis)
                } else {
                    Color.clear.frame(width: 10, height: 1)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mode == .play ? L("a11y.tiles", chars.filter { $0.isLetter || $0.isNumber }.count) : answer)
    }
}

struct TimerRing: View {
    let left: Int
    let total: Int
    var body: some View {
        let frac = Double(max(0, left)) / Double(max(1, total))
        let low = left <= 10
        ZStack {
            Circle().stroke(Color(.tertiarySystemFill), lineWidth: 7)
            Circle().trim(from: 0, to: frac)
                .stroke(low ? Color.red : Color.brand, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: left)
            Text("\(max(0, left))")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(low ? .red : .primary)
                .contentTransition(.numericText())
        }
        .frame(width: 66, height: 66)
        .padding(4)   // stroke is centred on the edge; keep it from being clipped by the scroll view
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("a11y.timer", max(0, left)))
    }
}

struct SpeakButton: View {
    let text: String
    var lang: Lang = .en
    var body: some View {
        Button { Speech.shared.say(text, lang: lang) } label: {
            Image(systemName: "speaker.wave.2.fill")
                .padding(10)
                .background(Color.brand.opacity(0.14), in: Circle())
        }
        .accessibilityLabel(L("a11y.speak"))
    }
}

struct Shake: GeometryEffect {
    var amount: CGFloat = 8
    var shakes: CGFloat
    var animatableData: CGFloat { get { shakes } set { shakes = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: amount * sin(shakes * .pi * 4), y: 0))
    }
}

// MARK: - Energy

func formatCountdown(_ t: TimeInterval) -> String {
    let s = max(0, Int(t.rounded(.up)))
    return String(format: "%d:%02d", s / 60, s % 60)
}

/// Compact energy indicator; tap to open the energy sheet.
struct EnergyPill: View {
    @Environment(AppStore.self) private var store
    @State private var showSheet = false
    var body: some View {
        Button { Haptics.tap(); showSheet = true } label: {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let st = store.energyState(at: ctx.date)
                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill").foregroundStyle(st.count == 0 ? Color.red : Color.energy)
                    Text(store.isPremium ? "∞" : "\(st.count)/\(AppStore.maxEnergy)").font(.subheadline.weight(.heavy).monospacedDigit()).foregroundStyle(.primary)
                    if let n = st.nextIn {
                        Text(formatCountdown(n)).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                .overlay(Capsule().stroke(st.count == 0 ? Color.red.opacity(0.5) : .clear, lineWidth: 1.5))
                .accessibilityLabel(L("a11y.energy", st.count, AppStore.maxEnergy))
            }
        }
        .buttonStyle(PressStyle())
        .sheet(isPresented: $showSheet) { EnergySheet().presentationDetents([.large]) }
    }
}

struct EnergySheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showPremium = false
    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let st = store.energyState(at: ctx.date)
                ScrollView {
                    VStack(spacing: 16) {
                        Text(L("energy.title")).font(.title2.weight(.heavy)).padding(.top, 8)
                        HStack(spacing: 8) {
                            ForEach(0..<AppStore.maxEnergy, id: \.self) { i in
                                Image(systemName: "bolt.fill")
                                    .font(.title2)
                                    .foregroundStyle(i < st.count ? Color.energy : Color(.tertiarySystemFill))
                                    .scaleEffect(i < st.count ? 1 : 0.85)
                            }
                        }
                        if store.isPremium {
                            Text(L("energy.unlimited")).font(.headline).foregroundStyle(.green)
                        } else if let n = st.nextIn {
                            Text(L("energy.next", formatCountdown(n))).font(.headline.monospacedDigit())
                        } else {
                            Text(L("energy.full")).font(.headline).foregroundStyle(.green)
                        }
                        Text(L("energy.rules")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal)
                        Card {
                            VStack(alignment: .leading, spacing: 4) {
                                Label(L("energy.earn.title"), systemImage: "rectangle.stack.fill").font(.subheadline.weight(.bold)).foregroundStyle(.teal)
                                Text(L("energy.earn.body", AppStore.maxEarnPerDay, store.energyEarnedToday, AppStore.maxEarnPerDay)).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        if !store.isPremium {
                            BigButton(title: L("energy.refill", AppStore.refillCost), icon: "bolt.badge.plus.fill", tint: .energy,
                                      disabled: st.count >= AppStore.maxEnergy || store.data.coins < AppStore.refillCost) {
                                if store.refillOne() { Haptics.success() }
                            }
                            Text(L("energy.coins", store.data.coins)).font(.caption).foregroundStyle(.secondary)
                            BigButton(title: "👑 " + L("energy.unlimitedCta"), tint: .brand, prominent: false) { showPremium = true }
                        }
                        Button(L("close")) { dismiss() }.padding(.bottom, 8)
                    }
                    .padding(.horizontal, 24)
                }
            }
            .navigationDestination(isPresented: $showPremium) { PremiumView() }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct LangPair: View {
    let native: Lang
    let target: Lang
    var body: some View {
        HStack(spacing: 4) {
            Text(native.flag)
            Image(systemName: "arrow.right").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            Text(target.flag)
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
    }
}


// MARK: - Layout & moderation helpers

extension View {
    /// Keeps content at a comfortable width on iPad instead of stretching it across the whole screen.
    func contentWidth(_ maxWidth: CGFloat = 680) -> some View { frame(maxWidth: maxWidth).frame(maxWidth: .infinity) }
}

/// "This translation looks wrong": an anonymous note sent to the content team.
struct ReportWordButton: View {
    let word: Word
    let lang: Lang
    @State private var sent = false
    @State private var confirm = false
    var body: some View {
        if OnlineConfig.isConfigured {
            Button { confirm = true } label: {
                Image(systemName: sent ? "checkmark.circle.fill" : "flag").foregroundStyle(sent ? Color.green : Color.secondary).padding(8)
            }
            .accessibilityLabel(L("report.word"))
            .confirmationDialog(L("report.word.title"), isPresented: $confirm, titleVisibility: .visible) {
                Button(L("report.word")) { Task { try? await Online.reportWord(id: word.id, lang: lang, note: word.answer(lang)); sent = true; Haptics.success() } }
            }
            .onChange(of: word.id) { _, _ in sent = false }
        }
    }
}
