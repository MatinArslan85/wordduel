import Foundation

/// Lightweight runtime localisation. Strings live in `Strings.raw` as "en|az|tr|ru|es|de|fr".
enum L10n {
    static var lang: Lang = .device
    static let table: [String: [String]] = {
        var t: [String: [String]] = [:]
        for (k, v) in Strings.raw { t[k] = v.components(separatedBy: "|") }
        return t
    }()
}

func L(_ key: String, _ args: CVarArg...) -> String {
    let row = L10n.table[key]
    var s = row.flatMap { $0.indices.contains(L10n.lang.index) ? $0[L10n.lang.index] : nil } ?? row?.first ?? key
    if s.isEmpty { s = row?.first ?? key }
    return args.isEmpty ? s : String(format: s, arguments: args)
}
