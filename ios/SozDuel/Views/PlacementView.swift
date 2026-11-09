import SwiftUI

/// Adaptive level test: 14 multiple-choice questions that move up after a correct answer and down after a mistake,
/// so the questions settle around the learner's level. The estimate is the highest CEFR level answered at 60% or better.
struct PlacementView: View {
    @Environment(\.dismiss) private var dismiss
    let native: Lang
    let target: Lang
    var onFinish: (String) -> Void

    private struct Question: Identifiable { let id = UUID(); let word: Word; let level: String; let options: [String]; let correct: String }
    private static let levels = ["A1", "A2", "B1", "B2", "C1"]
    private static let total = 14

    @State private var question: Question?
    @State private var index = 0
    @State private var step = 2                     // start at B1
    @State private var picked: String?
    @State private var asked: [String: Int] = [:]
    @State private var right: [String: Int] = [:]
    @State private var used: Set<String> = []
    @State private var finished: String?

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark").padding(10).background(Color(.secondarySystemGroupedBackground), in: Circle()) }
                    .accessibilityLabel(L("close"))
                Spacer()
                if finished == nil { Text("\(min(index + 1, Self.total))/\(Self.total)").font(.headline.monospacedDigit()) }
                Spacer(); Color.clear.frame(width: 38)
            }
            if let level = finished { resultView(level) }
            else if let q = question { questionView(q) }
            else { ProgressView().frame(maxHeight: .infinity) }
        }
        .contentWidth(560)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(20)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .onAppear { if question == nil { question = makeQuestion() } }
    }

    private func questionView(_ q: Question) -> some View {
        VStack(spacing: 20) {
            ProgressView(value: Double(index), total: Double(Self.total)).tint(.brand)
            Spacer(minLength: 0)
            Text(L("place.question")).font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Text(q.word.answer(target)).font(.system(size: 40, weight: .heavy, design: .rounded)).minimumScaleFactor(0.5).lineLimit(1)
                SpeakButton(text: q.word.answer(target), lang: target)
            }
            Chip(text: q.level, tint: .purple)
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                ForEach(q.options, id: \.self) { opt in
                    Button { choose(opt, q) } label: {
                        Text(opt).font(.headline).foregroundStyle(color(opt, q) == nil ? Color.primary : Color.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 15)
                            .background(color(opt, q) ?? Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(PressStyle()).disabled(picked != nil)
                }
            }
        }
    }

    private func resultView(_ level: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            MyTutu(mood: .happy, size: 110)
            Text(L("place.done")).font(.title2.weight(.heavy))
            Text(level).font(.system(size: 64, weight: .heavy, design: .rounded)).foregroundStyle(Color.brand)
            Text(L("place.result", level, suggested(level).label)).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer()
            BigButton(title: L("place.finish"), icon: "checkmark", tint: .brand) { onFinish(level); dismiss() }
        }
    }

    private func suggested(_ level: String) -> Difficulty { ["A1", "A2"].contains(level) ? .easy : (level == "B1" ? .normal : .hard) }

    private func color(_ opt: String, _ q: Question) -> Color? {
        guard let p = picked else { return nil }
        if opt == q.correct { return .green }
        return opt == p ? .red : nil
    }

    private func choose(_ opt: String, _ q: Question) {
        picked = opt
        let ok = opt == q.correct
        ok ? Haptics.success() : Haptics.warning()
        asked[q.level, default: 0] += 1
        if ok { right[q.level, default: 0] += 1 }
        step = ok ? min(Self.levels.count - 1, step + 1) : max(0, step - 1)     // staircase
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.7))
            picked = nil
            index += 1
            if index >= Self.total { finished = estimate() } else { question = makeQuestion() }
        }
    }

    /// Highest level with at least two answers and 60% correct.
    private func estimate() -> String {
        var best = "A1"
        for l in Self.levels { if let n = asked[l], n >= 2, Double(right[l] ?? 0) / Double(n) >= 0.6 { best = l } }
        return best
    }

    private func makeQuestion() -> Question? {
        let pool = WordBank.playable(native: native, target: target)
        var level = Self.levels[step]
        var candidates = pool.filter { $0.level == level && !used.contains($0.id) }
        if candidates.isEmpty { candidates = pool.filter { !used.contains($0.id) }; level = candidates.first?.level ?? level }
        guard let w = candidates.randomElement() else { return nil }
        used.insert(w.id)
        let correct = w.clue(native)
        var wrong = Array(Set(pool.filter { $0.id != w.id && $0.pos == w.pos && $0.level == w.level }.map { $0.clue(native) }.filter { $0 != correct })).shuffled().prefix(3)
        if wrong.count < 3 { wrong = Array(Set(pool.filter { $0.id != w.id }.map { $0.clue(native) }.filter { $0 != correct })).shuffled().prefix(3) }
        return Question(word: w, level: w.level, options: ([correct] + wrong).shuffled(), correct: correct)
    }
}
