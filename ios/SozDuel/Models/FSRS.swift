import Foundation

/// Free Spaced Repetition Scheduler (FSRS-4.5 style): each memory has a difficulty and a stability (days until recall drops to 90%).
/// Ratings: 1 = Again (forgot), 2 = Hard, 3 = Good, 4 = Easy.
enum FSRS {
    static let w: [Double] = [0.4872, 1.4003, 3.7145, 13.8206, 5.1618, 1.2298, 0.8975, 0.031, 1.6474, 0.1367, 1.0461, 2.1072, 0.0793, 0.3246, 1.587, 0.2272, 2.8755]
    static let decay = -0.5
    static let factor = 19.0 / 81.0
    static let retention = 0.9

    static func retrievability(elapsedDays t: Double, stability s: Double) -> Double { pow(1 + factor * max(0, t) / max(0.01, s), decay) }
    /// Days until retrievability falls to the desired retention.
    static func interval(stability s: Double, retention r: Double = retention) -> Double { s / factor * (pow(r, 1 / decay) - 1) }

    static func clampD(_ d: Double) -> Double { min(10, max(1, d)) }
    static func initialStability(_ g: Int) -> Double { max(0.1, w[g - 1]) }
    static func initialDifficulty(_ g: Int) -> Double { clampD(w[4] - w[5] * Double(g - 3)) }
    static func nextDifficulty(_ d: Double, _ g: Int) -> Double {
        let dp = d - w[6] * Double(g - 3)
        return clampD(w[7] * initialDifficulty(3) + (1 - w[7]) * dp)
    }
    static func recallStability(d: Double, s: Double, r: Double, g: Int) -> Double {
        let hard = g == 2 ? w[15] : 1
        let easy = g == 4 ? w[16] : 1
        return s * (1 + exp(w[8]) * (11 - d) * pow(s, -w[9]) * (exp(w[10] * (1 - r)) - 1) * hard * easy)
    }
    static func forgetStability(d: Double, s: Double, r: Double) -> Double {
        min(s, w[11] * pow(d, -w[12]) * (pow(s + 1, w[13]) - 1) * exp(w[14] * (1 - r)))
    }
}
