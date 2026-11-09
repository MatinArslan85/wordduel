import SwiftUI
import AVFoundation
import AudioToolbox
import UIKit

/// Haptic feedback wrapper that respects the user's setting.
enum Haptics {
    static var enabled = true
    static func success() { guard enabled else { return }; UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func error() { guard enabled else { return }; UINotificationFeedbackGenerator().notificationOccurred(.error) }
    static func warning() { guard enabled else { return }; UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    static func tap() { guard enabled else { return }; UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func tick() { guard enabled else { return }; UISelectionFeedbackGenerator().selectionChanged() }
}

/// Tiny synthesized sound effects (no audio assets needed).
enum SFX {
    enum Kind { case ok, bad, tick, end, win }
    static var enabled = true
    private static var players: [Kind: AVAudioPlayer] = [:]

    static func play(_ kind: Kind) {
        guard enabled else { return }
        if players[kind] == nil {
            let notes: [(Double, Double)]
            switch kind {
            case .ok: notes = [(660, 0.09), (990, 0.16)]
            case .bad: notes = [(180, 0.18)]
            case .tick: notes = [(880, 0.04)]
            case .end: notes = [(330, 0.14), (247, 0.24)]
            case .win: notes = [(523, 0.1), (659, 0.1), (784, 0.1), (1047, 0.25)]
            }
            players[kind] = try? AVAudioPlayer(data: wav(notes, square: kind == .bad))
            players[kind]?.volume = kind == .tick ? 0.25 : 0.5
            players[kind]?.prepareToPlay()
        }
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        players[kind]?.currentTime = 0
        players[kind]?.play()
    }

    private static func wav(_ notes: [(Double, Double)], square: Bool) -> Data {
        let rate = 22050.0
        var samples: [Int16] = []
        for (freq, dur) in notes {
            let n = Int(rate * dur)
            for i in 0..<n {
                let t = Double(i) / rate
                let env = min(1, Double(n - i) / (rate * 0.03)) * min(1, Double(i) / (rate * 0.005))
                var v = sin(2 * .pi * freq * t)
                if square { v = v >= 0 ? 0.6 : -0.6 }
                samples.append(Int16(v * env * 12000))
            }
        }
        var d = Data()
        func put32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
        func put16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
        d.append("RIFF".data(using: .ascii)!); put32(UInt32(36 + samples.count * 2))
        d.append("WAVEfmt ".data(using: .ascii)!); put32(16); put16(1); put16(1)
        put32(UInt32(rate)); put32(UInt32(rate) * 2); put16(2); put16(16)
        d.append("data".data(using: .ascii)!); put32(UInt32(samples.count * 2))
        samples.withUnsafeBufferPointer { d.append(Data(buffer: $0)) }
        return d
    }
}

/// Text-to-speech for pronunciation.
final class Speech {
    static let shared = Speech()
    private let synth = AVSpeechSynthesizer()
    func say(_ text: String, lang: Lang = .en) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: lang.speechCode) ?? AVSpeechSynthesisVoice(language: Lang.tr.speechCode)
        u.rate = 0.42
        synth.speak(u)
    }
}

import UserNotifications

/// Local notifications (no server needed).
enum Notifier {
    private static let energyID = "energy.full"
    /// Asked once, at the end of onboarding, never in the middle of a game.
    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func scheduleEnergyFull(at date: Date) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
            center.removePendingNotificationRequests(withIdentifiers: [energyID])
            let c = UNMutableNotificationContent()
            c.title = L("notif.title")
            c.body = L("notif.body")
            c.sound = .default
            let interval = max(5, date.timeIntervalSinceNow)
            center.add(UNNotificationRequest(identifier: energyID, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)))
        }
    }
    static func cancelEnergy() { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [energyID]) }
}
