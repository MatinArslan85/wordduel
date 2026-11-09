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
            var w = Word(id: c[0], category: cat, pos: c[2], level: c[3],
                         definition: (c.count > 12 && !c[12].isEmpty) ? c[12] : (defsEN[c[0]] ?? ""), example: c.count > 13 ? c[13] : "",
                         forms: Array(c[4..<11]), esSpain: c.count > 11 ? c[11] : "")
            w.defs = defs[c[0]] ?? []
            w.emoji = emojis[c[0]] ?? ""
            words.append(w)
        }
        return words
    }()

    /// definitions.tsv: id, az, tr, ru, es, de, fr
    private static let defs: [String: [String]] = {
        var d: [String: [String]] = [:]
        for line in loadText("definitions", env: "WORDDUEL_DEFS").split(separator: "\n") where !line.hasPrefix("#") {
            let c = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if c.count == 7 { d[c[0]] = Array(c[1...]) }
            else if c.count == 8 { d[c[0]] = Array(c[2...]) }       // 8 columns: id, en, az … fr
        }
        return d
    }()
    /// English definitions for words that have none in words.tsv (8-column rows of definitions.tsv).
    private static let defsEN: [String: String] = {
        var d: [String: String] = [:]
        for line in loadText("definitions", env: "WORDDUEL_DEFS").split(separator: "\n") where !line.hasPrefix("#") {
            let c = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if c.count == 8 { d[c[0]] = c[1] }
        }
        return d
    }()
    /// emoji.tsv: id, emoji
    private static let emojis: [String: String] = {
        var d: [String: String] = [:]
        for line in loadText("emoji", env: "WORDDUEL_EMOJI").split(separator: "\n") where !line.hasPrefix("#") {
            let c = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if c.count == 2 { d[c[0]] = c[1] }
        }
        return d
    }()

    private static func loadText(_ name: String = "words", env: String = "WORDDUEL_WORDS") -> String {
        if let u = Bundle(for: Token.self).url(forResource: name, withExtension: "tsv") ?? Bundle.main.url(forResource: name, withExtension: "tsv"),
           let s = try? String(contentsOf: u, encoding: .utf8) { return s }
        if let p = ProcessInfo.processInfo.environment[env], let s = try? String(contentsOfFile: p, encoding: .utf8) { return s }   // headless tests
        return ""
    }
    /// Words that can be played in a given clue style for this language pair.
    static func playable(native: Lang, target: Lang, style: ClueStyle) -> [Word] {
        let base = playable(native: native, target: target)
        switch style {
        case .definition: return base.filter { $0.hasDefinition(target) }
        case .picture: return base.filter { $0.hasPicture }
        default: return base
        }
    }

    private static let index: [String: Word] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static func word(id: String) -> Word? { index[id] }
    static func knows(_ ids: [String]) -> Bool { ids.allSatisfy { index[$0] != nil } }
}
