import Foundation
import AppIntents
import Observation
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Asks WidgetKit to refresh after the app state changes.
enum WidgetBridge {
    static func reload() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}

/// Starts, updates and ends the energy-refill Live Activity.
enum EnergyActivity {
    static func sync(remaining: Int, ref: Date) {
        #if canImport(ActivityKit)
        guard #available(iOS 16.2, *), ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let max = SharedSnapshot.maxEnergy
        guard remaining < max else {
            Task { for a in Activity<EnergyActivityAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
            return
        }
        let snap = SharedSnapshot(energy: remaining, energyRef: ref)
        guard let next = snap.state(at: Date()).next else { return }
        let full = ref.addingTimeInterval(Double(max - remaining) * SharedSnapshot.regen)
        let state = EnergyActivityAttributes.ContentState(energy: remaining, nextPoint: next, fullAt: full)
        let content = ActivityContent(state: state, staleDate: full)
        Task {
            if let a = Activity<EnergyActivityAttributes>.activities.first { await a.update(content) }
            else { _ = try? Activity.request(attributes: EnergyActivityAttributes(title: "WordDuel"), content: content) }
        }
        #endif
    }
}

/// Lets Shortcuts / Siri / Spotlight open the daily word.
@Observable @MainActor final class Router {
    static let shared = Router()
    var openDaily = false
    var tab: Int? = nil            // set to switch the main tab (1 = Learn, 3 = Profile…)
}

struct PlayDailyWordIntent: AppIntent {
    static let title: LocalizedStringResource = "Play the word of the day"
    static let description = IntentDescription("Opens WordDuel on today's word.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        Router.shared.openDaily = true
        return .result()
    }
}

struct EnergyStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "Check my energy"
    static let description = IntentDescription("Tells you how much energy you have in WordDuel.")
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let s = SharedSnapshot.load()
        let st = s.state(at: Date())
        if s.premium { return .result(dialog: "You have unlimited energy.") }
        if let next = st.next {
            let mins = Int(next.timeIntervalSinceNow / 60) + 1
            return .result(dialog: "You have \(st.count) of \(SharedSnapshot.maxEnergy) energy. The next point arrives in \(mins) minutes.")
        }
        return .result(dialog: "Your energy is full: \(SharedSnapshot.maxEnergy) of \(SharedSnapshot.maxEnergy).")
    }
}

struct WordDuelShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PlayDailyWordIntent(), phrases: ["Play the word of the day in \(.applicationName)", "Open \(.applicationName) daily word"],
                    shortTitle: "Word of the day", systemImageName: "calendar")
        AppShortcut(intent: EnergyStatusIntent(), phrases: ["Check my energy in \(.applicationName)", "How much energy do I have in \(.applicationName)"],
                    shortTitle: "Energy", systemImageName: "bolt.fill")
    }
}
