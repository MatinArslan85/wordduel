import Foundation

/// Time that cannot be moved by changing the device clock during a run.
/// - within a launch it advances with the system's continuous (sleep-aware) clock, so later clock edits are ignored;
/// - when the server is reachable it is re-anchored to server time, which undoes clock changes made while the app was closed;
/// - it never moves backwards relative to the last time the app saved (`floor`).
/// Offline clock changes before launch cannot be detected; that limit is documented in docs/QA_REPORT.md.
enum TrustedClock {
    private struct Anchor { var date: Date; var instant: ContinuousClock.Instant }
    nonisolated(unsafe) private static var anchor = Anchor(date: Date(), instant: .now)
    nonisolated(unsafe) private(set) static var serverSynced = false

    static var now: Date {
        let d = ContinuousClock.now - anchor.instant
        return anchor.date.addingTimeInterval(Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18)
    }

    /// Re-anchors to a server timestamp.
    static func adopt(server: Date) { anchor = Anchor(date: server, instant: .now); serverSynced = true }

    /// Never report a time earlier than `stamp` (the device clock was set back).
    static func floor(to stamp: Date) { if now < stamp { anchor = Anchor(date: stamp, instant: .now) } }

    /// Parses PostgREST timestamps such as "2026-11-09T12:31:17.448171+00:00".
    static func parse(_ s: String) -> Date? {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        let g = ISO8601DateFormatter(); g.formatOptions = [.withInternetDateTime]
        if let d = g.date(from: s) { return d }
        // microseconds (6 digits) are not accepted by ISO8601DateFormatter: trim to milliseconds
        if let r = s.range(of: #"\.\d+"#, options: .regularExpression) {
            let frac = String(s[r].prefix(4))
            return f.date(from: s.replacingCharacters(in: r, with: frac))
        }
        return nil
    }
}
