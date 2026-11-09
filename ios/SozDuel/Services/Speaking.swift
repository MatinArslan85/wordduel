import SwiftUI
import Speech
import AVFoundation

/// One-shot pronunciation check: the player says the word, we compare the recognised text with the answer.
@Observable @MainActor
final class PronunciationCoach {
    enum State: Equatable { case idle, listening, result(heard: String, ok: Bool), unavailable, denied }
    var state: State = .idle

    private let engine = AVAudioEngine()
    private var task: SFSpeechRecognitionTask?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var lastHeard = ""
    private var session = 0

    static func supports(_ lang: Lang) -> Bool { SFSpeechRecognizer(locale: Locale(identifier: lang.speechCode))?.isAvailable ?? false }

    func listen(for word: Word, lang: Lang) {
        guard let rec = SFSpeechRecognizer(locale: Locale(identifier: lang.speechCode)), rec.isAvailable else { state = .unavailable; return }
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor in
                guard let self else { return }
                guard status == .authorized else { self.state = .denied; return }
                AVAudioApplication.requestRecordPermission { granted in
                    Task { @MainActor in
                        guard granted else { self.state = .denied; return }
                        self.start(rec, word: word, lang: lang)
                    }
                }
            }
        }
    }

    private func start(_ rec: SFSpeechRecognizer, word: Word, lang: Lang) {
        stopAudio()
        session += 1
        let mine = session
        lastHeard = ""
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try? audio.setActive(true, options: .notifyOthersOnDeactivation)
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.contextualStrings = [word.answer(lang)]
        request = req
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buf, _ in req.append(buf) }
        engine.prepare()
        do { try engine.start() } catch { state = .unavailable; return }
        state = .listening
        task = rec.recognitionTask(with: req) { [weak self] res, err in
            Task { @MainActor in
                guard let self, self.session == mine else { return }
                if let res {
                    self.lastHeard = res.bestTranscription.formattedString
                    if res.isFinal || Self.matches(self.lastHeard, word, lang) { self.finish(word, lang) }
                } else if err != nil, self.state == .listening { self.finish(word, lang) }
            }
        }
        Task {
            try? await Task.sleep(for: .seconds(6))
            if self.session == mine, self.state == .listening { self.finish(word, lang) }
        }
    }

    private func finish(_ word: Word, _ lang: Lang) {
        guard state == .listening else { return }
        let ok = Self.matches(lastHeard, word, lang)
        stopAudio()
        state = lastHeard.isEmpty ? .idle : .result(heard: lastHeard, ok: ok)
        ok ? Haptics.success() : Haptics.warning()
    }

    private func stopAudio() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio(); task?.cancel(); request = nil; task = nil
    }

    func reset() { session += 1; stopAudio(); state = .idle }

    /// Accepts exact matches, a matching word inside a longer phrase, and near misses on longer words.
    static func matches(_ heard: String, _ word: Word, _ lang: Lang) -> Bool {
        let accepted = word.accepted(lang)
        let whole = fold(heard)
        if accepted.contains(whole) { return true }
        let parts = heard.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map { fold(String($0)) }
        if parts.contains(where: accepted.contains) { return true }
        return accepted.contains { a in a.count >= 6 && distance(a, whole) <= 1 }
    }

    private static func distance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }; if y.isEmpty { return x.count }
        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count { cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1)) }
            prev = cur
        }
        return prev[y.count]
    }
}

struct PronounceButton: View {
    let word: Word
    let lang: Lang
    @State private var coach = PronunciationCoach()

    var body: some View {
        if PronunciationCoach.supports(lang) {
            VStack(spacing: 6) {
                Button { coach.state == .listening ? coach.reset() : coach.listen(for: word, lang: lang) } label: {
                    Label(coach.state == .listening ? L("say.listening") : L("say.button"), systemImage: coach.state == .listening ? "waveform" : "mic.fill")
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Color.brand.opacity(0.14), in: Capsule())
                        .symbolEffect(.pulse, isActive: coach.state == .listening)
                }
                switch coach.state {
                case .result(let heard, let ok):
                    Text((ok ? "✅ " : "🔁 ") + L("say.heard", heard)).font(.footnote.weight(.semibold)).foregroundStyle(ok ? .green : .orange)
                case .denied: Text(L("say.denied")).font(.caption).foregroundStyle(.secondary)
                case .unavailable: Text(L("say.unavailable")).font(.caption).foregroundStyle(.secondary)
                default: EmptyView()
                }
            }
            .onChange(of: word.id) { _, _ in coach.reset() }
            .onDisappear { coach.reset() }
        }
    }
}
