import Foundation
import BackgroundTasks
import UserNotifications
import MetricKit

/// Opportunistic background check: tells the player when an online-duel opponent has finished.
/// iOS decides when (or whether) it runs; the app also polls while a result screen is open.
enum DuelWatcher {
    static let id = "com.matinarslan.sozduel.duelcheck"
    private static let notifiedKey = "wordduel.notifiedDuels"

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: id, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else { task.setTaskCompleted(success: false); return }
            handle(refresh)
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 20 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handle(_ task: BGAppRefreshTask) {
        schedule()
        let work = Task {
            let codes = pendingCodes()
            var notified = Set(UserDefaults.standard.stringArray(forKey: notifiedKey) ?? [])
            for code in codes where !notified.contains(code) {
                guard let s = try? await Online.duelState(code: code), s.finished, let outcome = s.outcome else { continue }
                notified.insert(code)
                let c = UNMutableNotificationContent()
                c.title = L("online.notif.title")
                c.body = outcome > 0 ? L("online.won") : (outcome == 0 ? L("online.draw") : L("online.lost"))
                c.sound = .default
                try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "duel.\(code)", content: c, trigger: nil))
            }
            UserDefaults.standard.set(Array(notified.suffix(50)), forKey: notifiedKey)
            task.setTaskCompleted(success: true)
        }
        task.expirationHandler = { work.cancel() }
    }

    /// Codes of my duels that I finished but the opponent has not (read straight from the saved state).
    private static func pendingCodes() -> [String] {
        guard let raw = try? Data(contentsOf: AppStore.storageURL), let p = try? JSONDecoder().decode(Persisted.self, from: raw) else { return [] }
        return p.onlineDuels
    }
}

/// Receives Apple's crash/hang diagnostics (MetricKit). Stored locally; uploaded only when the player opted in.
final class DiagnosticsCollector: NSObject, MXMetricManagerSubscriber {
    static let shared = DiagnosticsCollector()
    var uploadEnabled: () -> Bool = { false }

    func start() { MXMetricManager.shared.add(self) }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for p in payloads {
            let json = String(data: p.jsonRepresentation(), encoding: .utf8) ?? ""
            let dir = AppStore.storageURL.deletingLastPathComponent().appendingPathComponent("diagnostics", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? json.write(to: dir.appendingPathComponent("\(Int(Date().timeIntervalSince1970)).json"), atomically: true, encoding: .utf8)
            if uploadEnabled() { Task { await Online.sendCrash(String(json.prefix(15000))) } }
        }
    }
}
