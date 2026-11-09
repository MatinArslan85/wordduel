import Foundation

/// The vocabulary. Rows live in `words.tsv` (bundled resource) so the bank can grow to thousands of entries
/// without a giant Swift literal. Columns:
/// id, category, pos, level, en, az, tr, ru, es, de, fr, es_spain, definition, example
/// - alternatives inside a form are separated by "/"
/// - a trailing "(gloss)" disambiguates a clue and is ignored when checking answers
enum WordBank {
    /// Bump when the set of word ids changes: online duels refuse decks from a newer bank.
    static let version = 3

    private final class Token {}

    static let all: [Word] = {
        let text = loadText()
        var words: [Word] = []
        var seen = Set<String>()
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            if line.hasPrefix("#") { continue }
            let c = line.split(separator: "\t", maxSplits: 13, omittingEmptySubsequences: false).map(String.init)
            guard c.count >= 11, let cat = WordCategory(rawValue: c[1]), !seen.contains(c[0]) else { continue }
            seen.insert(c[0])
            words.append(Word(id: c[0], category: cat, pos: c[2], level: c[3],
                              definition: c.count > 12 ? c[12] : "", example: c.count > 13 ? c[13] : "",
                              forms: Array(c[4..<11]), esSpain: c.count > 11 ? c[11] : ""))
        }
        return words
    }()

    private static func loadText() -> String {
        if let u = Bundle(for: Token.self).url(forResource: "words", withExtension: "tsv") ?? Bundle.main.url(forResource: "words", withExtension: "tsv"),
           let s = try? String(contentsOf: u, encoding: .utf8) { return s }
        if let p = ProcessInfo.processInfo.environment["WORDDUEL_WORDS"], let s = try? String(contentsOfFile: p, encoding: .utf8) { return s }   // headless tests
        return ""
    }

    private static let index: [String: Word] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static func word(id: String) -> Word? { index[id] }
    static func knows(_ ids: [String]) -> Bool { ids.allSatisfy { index[$0] != nil } }
}
