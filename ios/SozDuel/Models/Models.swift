import SwiftUI

// MARK: - Languages

enum Lang: String, CaseIterable, Codable, Identifiable {
    case en, az, tr, ru, es, de, fr
    var id: String { rawValue }
    var index: Int { Lang.allCases.firstIndex(of: self) ?? 0 }
    var nativeName: String {
        switch self {
        case .en: return "English"; case .az: return "Azərbaycanca"; case .tr: return "Türkçe"; case .ru: return "Русский"
        case .es: return "Español"; case .de: return "Deutsch"; case .fr: return "Français"
        }
    }
    var flag: String {
        switch self { case .en: return "🇬🇧"; case .az: return "🇦🇿"; case .tr: return "🇹🇷"; case .ru: return "🇷🇺"; case .es: return "🇪🇸"; case .de: return "🇩🇪"; case .fr: return "🇫🇷" }
    }
    var speechCode: String {
        switch self { case .en: return "en-US"; case .az: return "az-AZ"; case .tr: return "tr-TR"; case .ru: return "ru-RU"; case .es: return "es-ES"; case .de: return "de-DE"; case .fr: return "fr-FR" }
    }
    var locale: Locale { Locale(identifier: rawValue) }
    /// Best default UI language for the device.
    static var device: Lang {
        let code = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "en"
        return Lang(rawValue: String(code)) ?? .en
    }
}

/// Lenient comparison key: ignores case, accents, spaces and punctuation.
func fold(_ s: String) -> String {
    var t = s.lowercased()
    t = t.replacingOccurrences(of: "ə", with: "e").replacingOccurrences(of: "ı", with: "i")
        .replacingOccurrences(of: "œ", with: "oe").replacingOccurrences(of: "æ", with: "ae").replacingOccurrences(of: "ß", with: "ss")
    t = t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    return t.filter { $0.isLetter || $0.isNumber }
}

/// Strict comparison key: only case, spaces and punctuation are ignored; accents must be typed.
func foldKeepingAccents(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }

// MARK: - Words

enum WordCategory: String, CaseIterable, Codable, Identifiable {
    case animals, food, nature, home, people, travel, feelings, body, ielts
    case family, clothes, jobs, transport, sports, health, tech, city, time, actions, describing, school, shopping
    var id: String { rawValue }
    var title: String { L("cat." + rawValue) }
    var emoji: String {
        switch self {
        case .animals: return "🦁"; case .food: return "🍎"; case .nature: return "🌿"; case .home: return "🏠"; case .people: return "👥"
        case .travel: return "✈️"; case .feelings: return "💭"; case .body: return "🖐️"; case .ielts: return "🎓"
        case .family: return "👨‍👩‍👧"; case .clothes: return "👕"; case .jobs: return "💼"; case .transport: return "🚗"; case .sports: return "⚽"
        case .health: return "🏥"; case .tech: return "💻"; case .city: return "🏙️"; case .time: return "⏰"; case .actions: return "🏃"
        case .describing: return "🎨"; case .school: return "📚"; case .shopping: return "🛍️"
        }
    }
}

extension Lang {
    /// Spanish learners can choose Spain's vocabulary instead of Latin American (computadora → ordenador).
    nonisolated(unsafe) static var spanishFromSpain = false
}

struct Word: Identifiable, Hashable {
    let id: String               // stable concept key (English headword)
    let category: WordCategory
    let pos: String
    let level: String            // CEFR
    let definition: String       // English definition (optional)
    let example: String          // English example sentence (optional)
    let forms: [String]          // one entry per Lang (in Lang.allCases order); alternatives separated by "/"
    var esSpain: String = ""     // Spain's variant for Spanish (optional)
    var defs: [String] = []      // definitions in az, tr, ru, es, de, fr (English lives in `definition`); empty when not written
    var emoji: String = ""       // picture clue (a single emoji), empty for abstract words

    private static func strip(_ s: String) -> String {
        guard let r = s.range(of: #"\s*\([^)]*\)\s*$"#, options: .regularExpression) else { return s }
        return String(s[s.startIndex..<r.lowerBound])
    }
    private func rawAlts(_ l: Lang) -> [String] {
        var parts = forms[l.index].split(separator: "/").map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if l == .es, !esSpain.isEmpty {
            let spain = esSpain.split(separator: "/").map { String($0).trimmingCharacters(in: .whitespaces) }
            parts = Lang.spanishFromSpain ? spain + parts : parts + spain
        }
        return parts
    }
    /// Answers (a "(gloss)" suffix is removed).
    func alts(_ l: Lang) -> [String] { rawAlts(l).map(Word.strip) }
    /// Canonical answer shown on tiles.
    func answer(_ l: Lang) -> String { alts(l).first ?? "" }
    /// Everything we accept as a correct answer (folded).
    func accepted(_ l: Lang) -> Set<String> { Set(alts(l).map(fold)) }
    /// Accepted answers when accents must be typed exactly.
    func acceptedStrict(_ l: Lang) -> Set<String> { Set(alts(l).map(foldKeepingAccents)) }
    /// Text used as a clue when this language is the learner's native language (keeps the "(gloss)").
    func clue(_ l: Lang) -> String { rawAlts(l).prefix(2).joined(separator: ", ") }
    func letters(_ l: Lang) -> Int { answer(l).filter { $0.isLetter || $0.isNumber }.count }
    func lengthLevel(_ l: Lang) -> Int { let n = letters(l); return n <= 5 ? 1 : (n <= 7 ? 2 : 3) }
    var posKey: String { "pos." + pos }
    var hasDefinition: Bool { !definition.isEmpty }
    /// Definition written in `l` itself (the language being learned), "" when none exists.
    func definition(_ l: Lang) -> String {
        if l == .en { return definition }
        let i = l.index - 1
        return defs.indices.contains(i) ? defs[i] : ""
    }
    func hasDefinition(_ l: Lang) -> Bool { !definition(l).isEmpty }
    var hasPicture: Bool { !emoji.isEmpty }

    static let maxLetters = 16
    func playable(native: Lang, target: Lang) -> Bool {
        guard native != target else { return false }
        let a = answer(target), c = answer(native)
        guard !a.isEmpty, !c.isEmpty else { return false }
        let n = letters(target)
        return n >= 3 && n <= Word.maxLetters && fold(a) != fold(c)
    }
}

extension WordBank {
    private nonisolated(unsafe) static var cache: [String: [Word]] = [:]
    static func playable(native: Lang, target: Lang) -> [Word] {
        let key = native.rawValue + target.rawValue + (Lang.spanishFromSpain ? "s" : "l")
        if let c = cache[key] { return c }
        let list = all.filter { $0.playable(native: native, target: target) }
        cache[key] = list
        return list
    }
}

enum ClueStyle: String, Codable, CaseIterable, Identifiable {
    case translation, definition, picture, cloze, audio
    var id: String { rawValue }
    var title: String { L("clue." + rawValue) }
    var info: String { L("clue." + rawValue + ".info") }
}

// MARK: - Modes & difficulty

enum GameMode: String, CaseIterable, Codable, Identifiable {
    case duel, party, solo, speed, daily, online
    var id: String { rawValue }
    var title: String { L("mode.\(rawValue)") }
    var subtitle: String { L("mode.\(rawValue).sub") }
    var symbol: String {
        switch self { case .duel: return "bolt.horizontal.fill"; case .party: return "party.popper.fill"; case .solo: return "person.fill"; case .speed: return "timer"; case .daily: return "calendar"; case .online: return "globe" }
    }
    var emoji: String {
        switch self { case .duel: return "⚔️"; case .party: return "🎉"; case .solo: return "🦜"; case .speed: return "⚡"; case .daily: return "📅"; case .online: return "🌐" }
    }
    var color: Color {
        switch self {
        case .duel: return Color(hex: 0x3B82F6); case .party: return Color(hex: 0xEC4899); case .solo: return Color(hex: 0x22C55E)
        case .speed: return Color(hex: 0xF59E0B); case .daily: return Color(hex: 0x8B5CF6); case .online: return Color(hex: 0x0EA5E9)
        }
    }
    var hasTasks: Bool { self == .duel || self == .party }
    var minPlayers: Int { self == .duel ? 2 : (self == .party ? 3 : 1) }
    var maxPlayers: Int { self == .duel ? 2 : (self == .party ? 6 : 1) }
    /// Daily word is free; every round of the other modes costs one energy.
    var costsEnergy: Bool { self != .daily }
}

enum Difficulty: String, CaseIterable, Codable, Identifiable {
    case easy, normal, hard
    var id: String { rawValue }
    var label: String { L("diff." + rawValue) }
    var time: Int { switch self { case .easy: return 75; case .normal: return 60; case .hard: return 45 } }
    var hintCost: Int { switch self { case .easy: return 10; case .normal: return 15; case .hard: return 20 } }
    var revealBonus: Int { switch self { case .easy: return 1; case .normal: return 0; case .hard: return -1 } }
    var levels: [Int] { switch self { case .easy: return [1, 2]; case .normal: return [1, 2, 3]; case .hard: return [2, 3] } }
    var color: Color { switch self { case .easy: return .green; case .normal: return .blue; case .hard: return .red } }
    var botSkill: Double { switch self { case .easy: return 0.45; case .normal: return 0.6; case .hard: return 0.75 } }
}

// MARK: - Truth / Dare

enum TaskKind: String, Codable {
    case truth, dare
    var title: String { L(rawValue) }
    var emoji: String { self == .truth ? "🗣️" : "🔥" }
    var subtitle: String { L(rawValue + ".sub") }
}

enum TaskPack: String, CaseIterable, Codable, Identifiable {
    case all, friends, family
    var id: String { rawValue }
    var title: String { L("pack." + rawValue) }
}

struct TaskItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String
    var kind: TaskKind
}

// MARK: - Game config

struct GameConfig {
    var mode: GameMode = .duel
    var names: [String] = ["Player 1", "Player 2"]
    var native: Lang = .en
    var target: Lang = .es
    var difficulty: Difficulty = .normal
    var category: WordCategory? = nil
    var clue: ClueStyle = .translation
    var pack: TaskPack = .all
    var rounds = 3
    var perPlayer = 7
    var timeScale = 1.0
    /// Practice words the player finds hard more often (single-player modes only).
    var adaptive = true
    /// Online duel: both players play this exact deck (word ids), identified by the room code.
    var forcedDeck: [String]? = nil
    /// Answers must carry the exact accents (otherwise accents are ignored).
    var strict = false
    var duelCode: String? = nil
}

// MARK: - Palette

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    static let brand = Color(hex: 0x4F46E5)
    static let energy = Color(hex: 0xF59E0B)
    static let p1 = Color(hex: 0x2563EB)
    static let p2 = Color(hex: 0xF97316)
    static let playerColors: [Color] = [.p1, .p2, Color(hex: 0x16A34A), Color(hex: 0x9333EA), Color(hex: 0xDB2777), Color(hex: 0x0D9488)]
    static func player(_ i: Int) -> Color { playerColors[i % playerColors.count] }
}
