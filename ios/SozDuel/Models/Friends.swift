import Foundation

/// One finished daily word, either mine or a friend's (imported from a challenge code).
struct ChallengeResult: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var day: Int
    var lang: String          // target language code
    var win: Bool
    var secs: Int
    var hints: Int
    var mine = false

    /// Lower is better: a win beats a loss, then fewer hints, then faster.
    var rankKey: Int { (win ? 0 : 1_000_000) + hints * 1000 + min(secs, 999) }
    /// Points for the weekly board.
    var points: Int { win ? max(1, 10 - hints * 2) + (secs <= 20 ? 3 : (secs <= 45 ? 1 : 0)) : 0 }
}

/// Serverless friend challenge: a compact, copy-pasteable code (`WD1-…`) carried inside the shared result text.
enum ChallengeCode {
    static let prefix = "WD1-"

    static func encode(_ r: ChallengeResult) -> String {
        let name = r.name.replacingOccurrences(of: ";", with: " ")
        let raw = "\(name);\(r.day);\(r.lang);\(r.win ? 1 : 0);\(r.secs);\(r.hints)"
        let b64 = Data(raw.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        return prefix + b64
    }

    /// Finds a code anywhere in pasted text.
    static func decode(_ text: String) -> ChallengeResult? {
        guard let r = text.range(of: #"WD1-[A-Za-z0-9_\-]+"#, options: .regularExpression) else { return nil }
        var b64 = String(text[r].dropFirst(prefix.count)).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        guard let data = Data(base64Encoded: b64), let raw = String(data: data, encoding: .utf8) else { return nil }
        let p = raw.components(separatedBy: ";")
        guard p.count == 6, let day = Int(p[1]), let secs = Int(p[4]), let hints = Int(p[5]), Lang(rawValue: p[2]) != nil else { return nil }
        let name = p[0].trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, day > 0 else { return nil }
        return ChallengeResult(name: String(name.prefix(24)), day: day, lang: p[2], win: p[3] == "1", secs: secs, hints: hints)
    }
}
