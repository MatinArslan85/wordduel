import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Compact app state shared with the widget extension, Live Activity and Shortcuts through an App Group.
/// This file is compiled into both the app and the widget extension.
struct SharedSnapshot: Codable, Equatable {
    static let group = "group.com.matinarslan.sozduel"
    static let key = "wordduel.snapshot"
    static let maxEnergy = 7
    static let regen: TimeInterval = 3600

    var energy = 7
    var energyRef = Date()
    var premium = false
    var streak = 0
    var coins = 0
    var dailyDone = false
    var native = "en"

    func save() {
        guard let d = UserDefaults(suiteName: Self.group), let raw = try? JSONEncoder().encode(self) else { return }
        d.set(raw, forKey: Self.key)
    }
    static func load() -> SharedSnapshot {
        guard let d = UserDefaults(suiteName: group), let raw = d.data(forKey: key), let s = try? JSONDecoder().decode(SharedSnapshot.self, from: raw) else { return SharedSnapshot() }
        return s
    }

    /// Energy at `now`, and when the next point arrives (same rule as the app: +1 per hour).
    func state(at now: Date) -> (count: Int, next: Date?) {
        if premium || energy >= Self.maxEnergy { return (Self.maxEnergy, nil) }
        let elapsed = max(0, now.timeIntervalSince(energyRef))
        let gained = Int(elapsed / Self.regen)
        let e = min(Self.maxEnergy, energy + gained)
        if e >= Self.maxEnergy { return (Self.maxEnergy, nil) }
        return (e, energyRef.addingTimeInterval(Double(gained + 1) * Self.regen))
    }
}

#if canImport(ActivityKit)
/// Live Activity that counts down to the next energy point.
struct EnergyActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var energy: Int
        var nextPoint: Date
        var fullAt: Date
    }
    var title: String
}
#endif
