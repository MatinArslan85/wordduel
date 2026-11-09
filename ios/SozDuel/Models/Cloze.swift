import Foundation

extension Word {
    /// Example sentence in `l` (every word has one in all 7 languages).
    func sentence(_ l: Lang) -> String? {
        guard let row = Sentences.table[id], row.indices.contains(l.index), !row[l.index].isEmpty else { return nil }
        return row[l.index]
    }

    /// The sentence with the answer replaced by a blank, or nil when the answer does not appear as a whole word
    /// (e.g. inflected forms in Turkish or Russian). Such sentences are still shown as plain examples.
    func cloze(_ l: Lang) -> String? {
        guard let s = sentence(l) else { return nil }
        let answerTokens = Word.tokens(answer(l)).map { fold($0.text) }
        guard !answerTokens.isEmpty else { return nil }
        let toks = Word.tokens(s)
        let folded = toks.map { fold($0.text) }
        guard folded.count >= answerTokens.count else { return nil }
        for i in 0...(folded.count - answerTokens.count) where Array(folded[i..<(i + answerTokens.count)]) == answerTokens {
            let range = toks[i].range.lowerBound..<toks[i + answerTokens.count - 1].range.upperBound
            return s.replacingCharacters(in: range, with: "____")
        }
        return nil
    }

    func hasCloze(_ l: Lang) -> Bool { cloze(l) != nil }

    private static func tokens(_ s: String) -> [(text: String, range: Range<String.Index>)] {
        var out: [(String, Range<String.Index>)] = []
        var i = s.startIndex
        while i < s.endIndex {
            if s[i].isLetter || s[i].isNumber {
                var j = i
                while j < s.endIndex, s[j].isLetter || s[j].isNumber { j = s.index(after: j) }
                out.append((String(s[i..<j]), i..<j))
                i = j
            } else { i = s.index(after: i) }
        }
        return out
    }
}
