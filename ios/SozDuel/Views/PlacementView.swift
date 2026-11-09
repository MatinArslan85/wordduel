import SwiftUI

/// A one-minute level test: 10 multiple-choice questions from A1 to C1 estimate the learner's CEFR level.
struct PlacementView: View {
    @Environment(\.dismiss) private var dismiss
    let native: Lang
    let target: Lang
    var onFinish: (String) -> Void

    private struct Question: Identifiable { let id = UUID(); let word: Word; let level: String; let options: [String]; let correct: String }
    private static let levels = ["A1", "A2", "B1", "B2", "C1"]

    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var picked: String?
    @State private var scores: [String: Int] = [:]
    @State private var finished: String?

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark").padding(10).background(Color(.secondarySystemGroupedBackground), in: Circle()) }
                    .accessibilityLabel(L("close"))
                Spacer()
                if finished == nil, !questions.isEmpty { Text("\(index + 1)/\(questions.count)").font(.headline.monospacedDigit()) }
                Spacer(); Color.clear.frame(width: 38)
            }
            if let level = finished { resultView(level) }
            else if let q = questions[safe: index] { questionView(q) }
            else { ProgressView().frame(maxHeight: .infinity) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(20)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .onAppear(perform: build)
    }

    private func questionView(_ q: Question) -> some View {
        VStack(spacing: 20) {
            ProgressView(value: Double(index), total: Double(questions.count)).tint(.brand)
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
        if ok { scores[q.level, default: 0] += 1 }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.7))
            picked = nil
            if index + 1 < questions.count { index += 1 } else { finished = estimate() }
        }
    }

    /// Highest level reached without a gap: at least one of two correct at that level and every level below it.
    private func estimate() -> String {
        var level = "A1"
        for l in Self.levels { if (scores[l] ?? 0) >= 1 { level = l } else { break } }
        return level
    }

    private func build() {
        guard questions.isEmpty else { return }
        let pool = WordBank.playable(native: native, target: target)
        var out: [Question] = []
        for lvl in Self.levels {
            for w in pool.filter({ $0.level == lvl }).shuffled().prefix(2) {
                let correct = w.clue(native)
                var wrong = Array(Set(pool.filter { $0.id != w.id && $0.pos == w.pos }.map { $0.clue(native) }.filter { $0 != correct })).shuffled().prefix(3)
                if wrong.count < 3 { wrong = Array(Set(pool.map { $0.clue(native) }.filter { $0 != correct })).shuffled().prefix(3) }
                out.append(Question(word: w, level: lvl, options: ([correct] + wrong).shuffled(), correct: correct))
            }
        }
        questions = out
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
