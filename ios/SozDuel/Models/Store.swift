import SwiftUI

struct Stats: Codable {
    var gamesPlayed = 0, wins = 0, totalPoints = 0
    var wordsFound = 0, wordsMissed = 0
    var bestWordStreak = 0, currentWordStreak = 0
    var fastestWin = 999
    var bestSpeed = 0
    var soloWins = 0, partyGames = 0, dailyPlayed = 0
    var hintsUsed = 0, perfectRounds = 0
    var roundsPlayed = 0
}

/// Spaced-repetition memory of one word (FSRS: difficulty + stability).
struct WordProgress: Codable {
    var box = 0                       // legacy v1 field, kept for migration only
    var due = Date()
    var correct = 0, wrong = 0, lapses = 0
    var stability = 0.0               // days until recall probability falls to 90%
    var difficulty = 5.0
    var last: Date?

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        box = (try? c.decode(Int.self, forKey: .box)) ?? 0
        due = (try? c.decode(Date.self, forKey: .due)) ?? Date()
        correct = (try? c.decode(Int.self, forKey: .correct)) ?? 0
        wrong = (try? c.decode(Int.self, forKey: .wrong)) ?? 0
        lapses = (try? c.decode(Int.self, forKey: .lapses)) ?? 0
        stability = (try? c.decode(Double.self, forKey: .stability)) ?? 0
        difficulty = (try? c.decode(Double.self, forKey: .difficulty)) ?? 5
        last = try? c.decode(Date.self, forKey: .last)
        if stability <= 0, box > 0 {       // migrate the old fixed-interval boxes
            stability = Double([0, 1, 3, 7, 14, 30][min(5, box)])
            last = Date()
        }
    }
    enum Keys: String, CodingKey { case box, due, correct, wrong, lapses, stability, difficulty, last }

    var isMastered: Bool { stability >= 30 }

    /// Applies one review (1 Again, 2 Hard, 3 Good, 4 Easy) and schedules the next one.
    mutating func review(rating g: Int, now: Date = Date()) {
        if stability <= 0 || last == nil {
            stability = FSRS.initialStability(g)
            difficulty = FSRS.initialDifficulty(g)
        } else {
            let elapsed = max(0, now.timeIntervalSince(last ?? now) / 86400)
            let r = FSRS.retrievability(elapsedDays: elapsed, stability: stability)
            if g == 1 {
                stability = max(0.1, FSRS.forgetStability(d: difficulty, s: stability, r: r))
                lapses += 1
            } else {
                stability = FSRS.recallStability(d: difficulty, s: stability, r: r, g: g)
            }
            difficulty = FSRS.nextDifficulty(difficulty, g)
        }
        g == 1 ? (wrong += 1) : (correct += 1)
        last = now
        if g == 1 {
            due = now                                   // forgotten words come straight back
        } else {
            let days = min(365, max(1, FSRS.interval(stability: stability).rounded()))   // vocabulary: never wait more than a year
            due = Calendar.current.date(byAdding: .day, value: Int(days), to: now) ?? now
        }
    }
}

enum Mastery: Int, CaseIterable, Identifiable {
    case easy, effort, hard
    var id: Int { rawValue }
    var title: String { L("mw.\(key)") }
    var detail: String { L("mw.\(key).d") }
    var key: String { ["easy", "effort", "hard"][rawValue] }
    var emoji: String { ["🟢", "🟡", "🔴"][rawValue] }
    var color: Color { [Color.green, Color.orange, Color.red][rawValue] }
}

/// How well the player knows one word, built from every attempt (time, hints, mistakes, misses).
struct WordStat: Codable {
    var attempts = 0, wins = 0, misses = 0
    var totalSecs = 0            // summed over wins
    var bestSecs = 999
    var hints = 0, wrongGuesses = 0
    var recent: [Int] = []       // grades of the last 5 attempts, newest last (0 easy, 1 effort, 2 hard)
    var last = Date()

    var avgSecs: Int { wins > 0 ? Int((Double(totalSecs) / Double(wins)).rounded()) : 0 }

    /// 0 = known quickly, 1 = found with effort, 2 = missed or found only with real help.
    static func grade(win: Bool, secs: Int, limit: Int, hints: Int, wrong: Int) -> Int {
        guard win else { return 2 }
        if hints >= 2 { return 2 }
        let ratio = Double(secs) / Double(max(1, limit))
        if hints == 1 || wrong >= 2 || ratio > 0.5 { return 1 }
        return 0
    }
    /// FSRS rating for a graded attempt: miss → Again, supported → Hard, effort → Good, fast → Easy.
    static func rating(win: Bool, grade: Int) -> Int { win ? [4, 3, 2][min(2, grade)] : 1 }

    /// Recency-weighted average of recent grades, 0...2.
    var score: Double {
        guard !recent.isEmpty else { return 1 }
        var num = 0.0, den = 0.0
        for (i, g) in recent.enumerated() { let w = Double(i + 1); num += w * Double(g); den += w }
        return num / den
    }
    var mastery: Mastery { score < 0.5 ? .easy : (score < 1.35 ? .effort : .hard) }

    mutating func add(win: Bool, secs: Int, limit: Int, hints: Int, wrong: Int) {
        attempts += 1
        win ? (wins += 1) : (misses += 1)
        if win { totalSecs += secs; if hints == 0 { bestSecs = min(bestSecs, secs) } }
        self.hints += hints; wrongGuesses += wrong
        recent.append(Self.grade(win: win, secs: secs, limit: limit, hints: hints, wrong: wrong))
        if recent.count > 5 { recent.removeFirst(recent.count - 5) }
        last = Date()
    }
}

struct DailyState: Codable {
    var lastDate = ""
    var streak = 0, best = 0
    var lastWon = false
    var lastShare = ""
}

struct AppSettings: Codable {
    var onboarded = false
    var native: Lang = Lang.device
    var target: Lang = Lang.device == .en ? .es : .en
    var sound = true, haptics = true, autoSpeak = true
    var theme = 0          // 0 system, 1 light, 2 dark
    var rounds = 3, perPlayer = 7
    var timeScale = 1.0
    var names = ["", "", "", "", "", ""]
    var energyReminder = true
    var dailyGoal = 5
    var adaptive = true
    var placement = ""     // CEFR level from the placement test ("" = not taken)
    var leaderboardName = ""   // non-empty = the player joined the global leaderboard under this name
    var spanishSpain = false   // Spanish vocabulary: Spain instead of Latin America
    var strictAccents = false  // answers must carry the exact accents
    var sendCrashReports = false   // opt-in anonymous crash reports
    var tutorialSeen = false

    init() {}

    // Tolerant decoding: a new field must never wipe the player's settings.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        let def = AppSettings.defaults
        onboarded = (try? c.decode(Bool.self, forKey: .onboarded)) ?? def.onboarded
        native = (try? c.decode(Lang.self, forKey: .native)) ?? def.native
        target = (try? c.decode(Lang.self, forKey: .target)) ?? def.target
        sound = (try? c.decode(Bool.self, forKey: .sound)) ?? true
        haptics = (try? c.decode(Bool.self, forKey: .haptics)) ?? true
        autoSpeak = (try? c.decode(Bool.self, forKey: .autoSpeak)) ?? true
        theme = (try? c.decode(Int.self, forKey: .theme)) ?? 0
        rounds = (try? c.decode(Int.self, forKey: .rounds)) ?? 3
        perPlayer = (try? c.decode(Int.self, forKey: .perPlayer)) ?? 7
        timeScale = (try? c.decode(Double.self, forKey: .timeScale)) ?? 1
        names = (try? c.decode([String].self, forKey: .names)) ?? def.names
        energyReminder = (try? c.decode(Bool.self, forKey: .energyReminder)) ?? true
        dailyGoal = (try? c.decode(Int.self, forKey: .dailyGoal)) ?? 5
        adaptive = (try? c.decode(Bool.self, forKey: .adaptive)) ?? true
        placement = (try? c.decode(String.self, forKey: .placement)) ?? ""
        leaderboardName = (try? c.decode(String.self, forKey: .leaderboardName)) ?? ""
        spanishSpain = (try? c.decode(Bool.self, forKey: .spanishSpain)) ?? false
        strictAccents = (try? c.decode(Bool.self, forKey: .strictAccents)) ?? false
        sendCrashReports = (try? c.decode(Bool.self, forKey: .sendCrashReports)) ?? false
        tutorialSeen = (try? c.decode(Bool.self, forKey: .tutorialSeen)) ?? false
    }
    private static let defaults = AppSettings()
    enum Keys: String, CodingKey { case onboarded, native, target, sound, haptics, autoSpeak, theme, rounds, perPlayer, timeScale, names, energyReminder, dailyGoal, adaptive, placement, leaderboardName, spanishSpain, strictAccents, sendCrashReports, tutorialSeen }
}

struct Persisted: Codable {
    var stats = Stats()
    var progress: [String: WordProgress] = [:]   // key: "<lang>.<wordId>"
    var found: Set<String> = []                  // key: "<lang>.<wordId>"
    var wordStats: [String: WordStat] = [:]      // key: "<lang>.<wordId>"
    var daily = DailyState()
    var settings = AppSettings()
    var coins = 0
    var xp = 0
    var goalDate = ""
    var goalCount = 0
    var energy = 7
    var energyRef = Date()
    var earnDate = ""
    var earnCount = 0
    var freezes = 0
    var premium = false
    var dailyHistory: [ChallengeResult] = []    // my own daily results
    var friendResults: [ChallengeResult] = []   // imported from friends' challenge codes
    var onlineDuels: [String] = []              // codes of my recent online duels (newest first)
    var blocked: [String] = []                  // player ids I blocked on the leaderboards
    var trustedStamp = Date(timeIntervalSince1970: 0)   // latest trusted time seen (clock cannot move before it)
    var achievements: Set<String> = []
    var owned: Set<String> = ["color.green", "hat.none", "face.none"]
    var color = "color.green", hat = "hat.none", face = "face.none"
    var customTasks: [TaskItem] = []
    var activeDays: [String] = []               // yyyy-MM-dd of days with any learning activity (last 60)
    var reviewDate = "", reviewCount = 0       // flashcards reviewed today
    var planBonusDate = ""                      // day the daily-plan bonus was claimed
    var lastCategory = ""                       // category of the last category game (for Quick start)
    var account = ""                            // username when signed in (the session token lives in the Keychain)
    var avatarEmoji = ""                        // emoji avatar (used when there is no photo)
    var avatarModified = Date(timeIntervalSince1970: 0)   // when the profile picture last changed (photo or emoji)
    var courses: [String] = []                  // languages the player learns (profiles), in display order
    var metaModified = Date(timeIntervalSince1970: 0)   // last local change (account sync)

    init() {}

    // Tolerant decoding so saved data survives app updates that add fields.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        stats = (try? c.decode(Stats.self, forKey: .stats)) ?? Stats()
        progress = Persisted.migrate((try? c.decode([String: WordProgress].self, forKey: .progress)) ?? [:])
        found = Set(Persisted.migrate(Array((try? c.decode(Set<String>.self, forKey: .found)) ?? [])))
        wordStats = (try? c.decode([String: WordStat].self, forKey: .wordStats)) ?? [:]
        daily = (try? c.decode(DailyState.self, forKey: .daily)) ?? DailyState()
        settings = (try? c.decode(AppSettings.self, forKey: .settings)) ?? AppSettings()
        coins = (try? c.decode(Int.self, forKey: .coins)) ?? 0
        xp = (try? c.decode(Int.self, forKey: .xp)) ?? 0
        goalDate = (try? c.decode(String.self, forKey: .goalDate)) ?? ""
        goalCount = (try? c.decode(Int.self, forKey: .goalCount)) ?? 0
        energy = (try? c.decode(Int.self, forKey: .energy)) ?? 7
        energyRef = (try? c.decode(Date.self, forKey: .energyRef)) ?? Date()
        earnDate = (try? c.decode(String.self, forKey: .earnDate)) ?? ""
        earnCount = (try? c.decode(Int.self, forKey: .earnCount)) ?? 0
        freezes = (try? c.decode(Int.self, forKey: .freezes)) ?? 0
        premium = (try? c.decode(Bool.self, forKey: .premium)) ?? false
        dailyHistory = (try? c.decode([ChallengeResult].self, forKey: .dailyHistory)) ?? []
        friendResults = (try? c.decode([ChallengeResult].self, forKey: .friendResults)) ?? []
        onlineDuels = (try? c.decode([String].self, forKey: .onlineDuels)) ?? []
        blocked = (try? c.decode([String].self, forKey: .blocked)) ?? []
        trustedStamp = (try? c.decode(Date.self, forKey: .trustedStamp)) ?? Date(timeIntervalSince1970: 0)
        achievements = (try? c.decode(Set<String>.self, forKey: .achievements)) ?? []
        activeDays = (try? c.decode([String].self, forKey: .activeDays)) ?? []
        reviewDate = (try? c.decode(String.self, forKey: .reviewDate)) ?? ""
        reviewCount = (try? c.decode(Int.self, forKey: .reviewCount)) ?? 0
        planBonusDate = (try? c.decode(String.self, forKey: .planBonusDate)) ?? ""
        lastCategory = (try? c.decode(String.self, forKey: .lastCategory)) ?? ""
        account = (try? c.decode(String.self, forKey: .account)) ?? ""
        avatarEmoji = (try? c.decode(String.self, forKey: .avatarEmoji)) ?? ""
        avatarModified = (try? c.decode(Date.self, forKey: .avatarModified)) ?? Date(timeIntervalSince1970: 0)
        courses = (try? c.decode([String].self, forKey: .courses)) ?? []
        metaModified = (try? c.decode(Date.self, forKey: .metaModified)) ?? Date(timeIntervalSince1970: 0)
        owned = (try? c.decode(Set<String>.self, forKey: .owned)) ?? ["color.green", "hat.none", "face.none"]
        color = (try? c.decode(String.self, forKey: .color)) ?? "color.green"
        hat = (try? c.decode(String.self, forKey: .hat)) ?? "hat.none"
        face = (try? c.decode(String.self, forKey: .face)) ?? "face.none"
        customTasks = (try? c.decode([TaskItem].self, forKey: .customTasks)) ?? []
    }
    enum Keys: String, CodingKey {
        case stats, progress, found, wordStats, daily, settings, coins, xp, goalDate, goalCount, energy, energyRef
        case earnDate, earnCount, freezes, premium, dailyHistory, friendResults, onlineDuels, blocked, trustedStamp, achievements, owned, color, hat, face, customTasks, activeDays, reviewDate, reviewCount, planBonusDate, lastCategory, account, courses, metaModified, avatarEmoji, avatarModified
    }

    /// v1 stored bare English words; v2 prefixes them with the language code.
    private static func migrate(_ a: [String]) -> [String] { a.map { $0.contains(".") ? $0 : "en." + $0 } }
    private static func migrate(_ d: [String: WordProgress]) -> [String: WordProgress] {
        Dictionary(uniqueKeysWithValues: d.map { ($0.key.contains(".") ? $0.key : "en." + $0.key, $0.value) })
    }
}

struct Achievement: Identifiable {
    let id: String, emoji: String
    let test: (Persisted) -> Bool
    var title: String { L("ach.\(id)") }
    var desc: String { L("ach.\(id).d") }
}

enum SkinKind { case color, hat, face }
struct Skin: Identifiable {
    let id: String, kind: SkinKind, price: Int, emoji: String
    var name: String { L("skin.\(id)") }
}

enum Catalog {
    static let freezePrice = 50
    static let maxFreezes = 2

    static let skins: [Skin] = [
        Skin(id: "color.green", kind: .color, price: 0, emoji: "🟢"),
        Skin(id: "color.blue", kind: .color, price: 40, emoji: "🔵"),
        Skin(id: "color.purple", kind: .color, price: 60, emoji: "🟣"),
        Skin(id: "color.red", kind: .color, price: 60, emoji: "🔴"),
        Skin(id: "color.gold", kind: .color, price: 150, emoji: "🟡"),
        Skin(id: "hat.none", kind: .hat, price: 0, emoji: "🚫"),
        Skin(id: "hat.party", kind: .hat, price: 50, emoji: "🎉"),
        Skin(id: "hat.crown", kind: .hat, price: 120, emoji: "👑"),
        Skin(id: "hat.top", kind: .hat, price: 90, emoji: "🎩"),
        Skin(id: "face.none", kind: .face, price: 0, emoji: "🚫"),
        Skin(id: "face.shades", kind: .face, price: 70, emoji: "😎"),
        Skin(id: "face.glasses", kind: .face, price: 50, emoji: "🤓"),
    ]
    static func skins(_ k: SkinKind) -> [Skin] { skins.filter { $0.kind == k } }

    static let achievements: [Achievement] = [
        Achievement(id: "first", emoji: "🐣") { $0.stats.wordsFound >= 1 },
        Achievement(id: "w10", emoji: "🎯") { $0.stats.wordsFound >= 10 },
        Achievement(id: "w50", emoji: "📚") { $0.stats.wordsFound >= 50 },
        Achievement(id: "w150", emoji: "🧠") { $0.stats.wordsFound >= 150 },
        Achievement(id: "streak5", emoji: "🔥") { $0.stats.bestWordStreak >= 5 },
        Achievement(id: "streak12", emoji: "🚀") { $0.stats.bestWordStreak >= 12 },
        Achievement(id: "fast", emoji: "⚡") { $0.stats.fastestWin <= 8 },
        Achievement(id: "games5", emoji: "🎮") { $0.stats.gamesPlayed >= 5 },
        Achievement(id: "wins5", emoji: "🏆") { $0.stats.wins >= 5 },
        Achievement(id: "solo", emoji: "🦜") { $0.stats.soloWins >= 1 },
        Achievement(id: "speed15", emoji: "💨") { $0.stats.bestSpeed >= 15 },
        Achievement(id: "daily3", emoji: "📅") { $0.daily.best >= 3 },
        Achievement(id: "daily7", emoji: "⭐") { $0.daily.best >= 7 },
        Achievement(id: "party", emoji: "🎉") { $0.stats.partyGames >= 1 },
        Achievement(id: "points1k", emoji: "💎") { $0.stats.totalPoints >= 1000 },
        Achievement(id: "mastered", emoji: "🎓") { p in p.progress.values.filter { $0.isMastered }.count >= 5 },
        Achievement(id: "polyglot", emoji: "🌍") { p in Set(p.found.compactMap { $0.split(separator: ".").first.map(String.init) }).count >= 2 },
    ]
}

/// Result of trying to turn a finished review session into an energy point.
enum EnergyReward { case earned, full, dailyLimit, tooShort, premium }

@Observable
final class AppStore {
    static let maxEnergy = 7
    static let regenSeconds: TimeInterval = 3600
    static let refillCost = 25            // coins per energy
    static let maxEarnPerDay = 2          // energy points earnable by reviewing, per day
    static let minReviewCards = 3

    var data: Persisted
    var toast: String?
    // Account sync state (not persisted)
    var syncing = false
    var lastSynced: Date?
    var syncError: String?
    var dirtyCourses: Set<String> = []
    var syncTask: Task<Void, Never>?
    var avatarImage: UIImage?
    var accountEmail = ""
    private let legacyKeys = ["wordduel.persisted.v2", "sozduel.persisted.v1"]
    static let appGroup = "group.com.matinarslan.sozduel"

    /// The owner's own Xcode (Debug) build is always Premium. Release/App Store builds never define OWNER_PREMIUM.
    static let ownerPremium: Bool = {
        #if OWNER_PREMIUM
        return true
        #else
        return false
        #endif
    }()

    /// State lives in a JSON file (not UserDefaults): it grows with every word learnt and is rewritten atomically, off the main thread.
    nonisolated(unsafe) static var storageURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("WordDuel", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("state-v3.json")
    }()
    private let saveQueue = DispatchQueue(label: "wordduel.save", qos: .utility)
    private var pendingSave: DispatchWorkItem?
    private var lastSnapshot: SharedSnapshot?

    init() {
        let ud = UserDefaults.standard
        if let raw = try? Data(contentsOf: Self.storageURL), let p = try? JSONDecoder().decode(Persisted.self, from: raw) {
            data = p
        } else if let key = legacyKeys.first(where: { ud.data(forKey: $0) != nil }), let raw = ud.data(forKey: key), let p = try? JSONDecoder().decode(Persisted.self, from: raw) {
            data = p
            // Players of the first (Azerbaijani-only) version skip onboarding with sensible defaults.
            if key == "sozduel.persisted.v1" { data.settings.native = .az; data.settings.target = .en; data.settings.onboarded = true }
            legacyKeys.forEach { ud.removeObject(forKey: $0) }                       // migrated: stop keeping a second copy
        } else { data = Persisted() }
        TrustedClock.floor(to: data.trustedStamp)
        if Self.ownerPremium { data.premium = true }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-dbgFresh") { data = Persisted() }
        if let i = args.firstIndex(of: "-dbgNative"), i + 1 < args.count, let l = Lang(rawValue: args[i + 1]) { data.settings.native = l; data.settings.onboarded = true; data.settings.tutorialSeen = true }
        if let i = args.firstIndex(of: "-dbgTarget"), i + 1 < args.count, let l = Lang(rawValue: args[i + 1]) { data.settings.target = l }
        if let i = args.firstIndex(of: "-dbgEnergy"), i + 1 < args.count, let e = Int(args[i + 1]) { data.energy = e; data.energyRef = TrustedClock.now.addingTimeInterval(-1500) }
        if args.contains("-dbgPremium") { data.premium = true }
        if args.contains("-dbgCoins") { data.coins = 500 }
        if let i = args.firstIndex(of: "-dbgJoin"), i + 1 < args.count { data.settings.leaderboardName = args[i + 1] }
        if args.contains("-dbgSeedFriends") {
            let day = GameEngine.dayNumber(), l = data.settings.target.rawValue
            data.dailyHistory = [ChallengeResult(name: "Matin", day: day, lang: l, win: true, secs: 31, hints: 1, mine: true),
                                 ChallengeResult(name: "Matin", day: day - 1, lang: l, win: true, secs: 18, hints: 0, mine: true)]
            data.friendResults = [ChallengeResult(name: "Aylin", day: day, lang: l, win: true, secs: 22, hints: 0),
                                  ChallengeResult(name: "Kenan", day: day, lang: l, win: false, secs: 90, hints: 2),
                                  ChallengeResult(name: "Aylin", day: day - 1, lang: l, win: true, secs: 40, hints: 1),
                                  ChallengeResult(name: "Kenan", day: day - 1, lang: l, win: true, secs: 55, hints: 0)]
            data.daily.lastShare = "WordDuel 🦜 #\(day)"
        }
        if args.contains("-dbgSeedStats") {
            let words = WordBank.playable(native: data.settings.native, target: data.settings.target)
            for (i, w) in words.prefix(14).enumerated() {
                var st = WordStat()
                switch i % 3 {
                case 0: st.add(win: true, secs: 6, limit: 60, hints: 0, wrong: 0); st.add(win: true, secs: 9, limit: 60, hints: 0, wrong: 0)
                case 1: st.add(win: true, secs: 38, limit: 60, hints: 1, wrong: 2)
                default: st.add(win: false, secs: 60, limit: 60, hints: 0, wrong: 3); st.add(win: true, secs: 50, limit: 60, hints: 3, wrong: 1)
                }
                data.wordStats[AppStore.pk(data.settings.target, w.id)] = st
                var pr = WordProgress(); pr.review(rating: i % 3 == 2 ? 1 : 3, now: Date().addingTimeInterval(-86400 * 2))
                data.progress[AppStore.pk(data.settings.target, w.id)] = pr
            }
        }
        if args.contains("-dbgCourses") {      // several learning profiles with some progress in each
            let n = data.settings.native
            let list = Lang.allCases.filter { $0 != n }.prefix(3)
            data.courses = list.map(\.rawValue)
            data.settings.target = list.first ?? data.settings.target
            for (ci, l) in list.enumerated() {
                for w in WordBank.playable(native: n, target: l).prefix(6 + ci * 4) {
                    var st = WordStat(); st.add(win: true, secs: 12, limit: 60, hints: 0, wrong: 0)
                    data.wordStats[AppStore.pk(l, w.id)] = st
                    data.found.insert(AppStore.pk(l, w.id))
                    var pr = WordProgress(); pr.review(rating: 3, now: Date().addingTimeInterval(-86400 * 2))
                    data.progress[AppStore.pk(l, w.id)] = pr
                }
            }
            data.xp = 180; data.coins = 40
        }
        #endif
        avatarImage = AvatarStore.load()
        applySettings()
    }

    func update(_ f: (inout Persisted) -> Void) {
        f(&data)
        let stamp = TrustedClock.now
        if stamp > data.trustedStamp { data.trustedStamp = stamp }
        data.metaModified = stamp
        if !data.account.isEmpty { dirtyCourses.insert(data.settings.target.rawValue); scheduleSync() }
        scheduleSave()
        applySettings()
        publishSnapshot()
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let snapshot = data, url = Self.storageURL
        let item = DispatchWorkItem { if let raw = try? JSONEncoder().encode(snapshot) { try? raw.write(to: url, options: .atomic) } }
        pendingSave = item
        saveQueue.asyncAfter(deadline: .now() + 0.4, execute: item)
    }

    /// Writes immediately (called when the app goes to the background).
    func flush() {
        pendingSave?.cancel()
        let snapshot = data, url = Self.storageURL
        saveQueue.sync { if let raw = try? JSONEncoder().encode(snapshot) { try? raw.write(to: url, options: .atomic) } }
    }

    func applySettings() {
        SFX.enabled = data.settings.sound
        Haptics.enabled = data.settings.haptics
        L10n.lang = data.settings.native
        Lang.spanishFromSpain = data.settings.spanishSpain
    }

    /// Small summary for widgets, Live Activities and Shortcuts (shared app-group defaults). Only written when it changed.
    func publishSnapshot() {
        let snap = SharedSnapshot(energy: data.energy, energyRef: data.energyRef, premium: data.premium, streak: currentStreak,
                                  coins: data.coins, dailyDone: dailyDoneToday, native: data.settings.native.rawValue)
        guard snap != lastSnapshot else { return }
        lastSnapshot = snap
        snap.save()
        WidgetBridge.reload()
    }

    var native: Lang { data.settings.native }
    var target: Lang { data.settings.target }
    var scheme: ColorScheme? { [nil, .light, .dark][min(2, max(0, data.settings.theme))] }
    var isPremium: Bool { data.premium }

    func setLanguages(native: Lang, target: Lang) {
        update {
            $0.settings.native = native
            let t = (target == native ? (native == .en ? Lang.es : Lang.en) : target)
            $0.settings.target = t
            if !$0.courses.contains(t.rawValue) { $0.courses.append(t.rawValue) }
        }
    }

    // MARK: Learning profiles (one per language learned)

    /// Languages being learned, in display order (never contains the native language; always contains the current target).
    var learningCourses: [Lang] {
        var l = data.courses.compactMap(Lang.init(rawValue:)).filter { $0 != native }
        if !l.contains(target) { l.insert(target, at: 0) }
        return l
    }
    func switchCourse(_ l: Lang) {
        guard l != native, l != target else { return }
        update { $0.settings.target = l; if !$0.courses.contains(l.rawValue) { $0.courses.append(l.rawValue) } }
        Haptics.tap()
    }
    func addCourse(_ l: Lang) { switchCourse(l); if l == native { return }; update { if !$0.courses.contains(l.rawValue) { $0.courses.append(l.rawValue) } } }
    /// Removes a language from the list. Its words and progress stay saved (adding it again restores them).
    func removeCourse(_ l: Lang) {
        let rest = learningCourses.filter { $0 != l }
        guard !rest.isEmpty else { return }
        update { $0.courses = rest.map(\.rawValue); if $0.settings.target == l { $0.settings.target = rest[0] } }
    }
    /// Found words, due reviews and total words seen for one language.
    func courseSummary(_ l: Lang) -> (found: Int, due: Int, seen: Int) {
        let pre = l.rawValue + "."
        let now = Date()
        let found = data.found.reduce(0) { $0 + ($1.hasPrefix(pre) ? 1 : 0) }
        var due = 0
        for (k, v) in data.progress where k.hasPrefix(pre) && v.due <= now { due += 1 }
        let seen = data.wordStats.keys.reduce(0) { $0 + ($1.hasPrefix(pre) ? 1 : 0) }
        return (found, due, seen)
    }


    // MARK: Energy

    /// Current energy and seconds until the next point, computed from timestamps (works while the app is closed).
    func energyState(at now: Date = TrustedClock.now) -> (count: Int, nextIn: TimeInterval?) {
        let max = Self.maxEnergy
        if data.premium || data.energy >= max { return (max, nil) }
        let elapsed = max0(now.timeIntervalSince(data.energyRef))
        let gained = Int(elapsed / Self.regenSeconds)
        let e = min(max, data.energy + gained)
        if e >= max { return (max, nil) }
        return (e, Self.regenSeconds - (elapsed - Double(gained) * Self.regenSeconds))
    }
    private func max0(_ x: Double) -> Double { x < 0 ? 0 : x }
    var energy: Int { energyState().count }
    func canSpendEnergy(for mode: GameMode) -> Bool { !mode.costsEnergy || data.premium || energy >= 1 }

    /// Settles regenerated energy into storage, then returns true after spending one point.
    @discardableResult
    func spendEnergy() -> Bool {
        if data.premium { return true }
        let now = TrustedClock.now
        let st = energyState(at: now)
        guard st.count >= 1 else { return false }
        var ref = data.energyRef
        if st.count >= Self.maxEnergy { ref = now }                  // timer starts when leaving the full state
        else { ref = now.addingTimeInterval(-(Self.regenSeconds - (st.nextIn ?? Self.regenSeconds))) }
        let remaining = st.count - 1
        update { $0.energy = remaining; $0.energyRef = ref }
        scheduleEnergyReminder(remaining: remaining, ref: ref)
        EnergyActivity.sync(remaining: remaining, ref: ref)
        return true
    }

    /// Adds one point, keeping the regeneration timer of the points that are still missing.
    private func addEnergyPoint() {
        let now = TrustedClock.now
        let st = energyState(at: now)
        let ref = now.addingTimeInterval(-(Self.regenSeconds - (st.nextIn ?? Self.regenSeconds)))
        update { $0.energy = st.count + 1; $0.energyRef = ref }
        scheduleEnergyReminder(remaining: st.count + 1, ref: ref)
        EnergyActivity.sync(remaining: st.count + 1, ref: ref)
    }

    /// Gives back the point of a round that was left before the first word was shown.
    func refundEnergy() {
        guard !data.premium, energyState().count < Self.maxEnergy else { return }
        addEnergyPoint()
    }

    @discardableResult
    func refillOne() -> Bool {
        let st = energyState()
        guard !data.premium, st.count < Self.maxEnergy, data.coins >= Self.refillCost else { return false }
        update { $0.coins -= Self.refillCost }
        addEnergyPoint()
        return true
    }

    var energyEarnedToday: Int { data.earnDate == Self.dayString() ? data.earnCount : 0 }

    /// Finishing a review session earns one energy point (limited per day) so learning feeds playing.
    func rewardReviewSession(cards: Int) -> EnergyReward {
        if data.premium { return .premium }
        guard cards >= Self.minReviewCards else { return .tooShort }
        guard energyEarnedToday < Self.maxEarnPerDay else { return .dailyLimit }
        guard energyState().count < Self.maxEnergy else { return .full }
        addEnergyPoint()
        let today = Self.dayString()
        update { $0.earnCount = ($0.earnDate == today ? $0.earnCount : 0) + 1; $0.earnDate = today }
        return .earned
    }

    private func scheduleEnergyReminder(remaining: Int, ref: Date) {
        guard data.settings.energyReminder, remaining < Self.maxEnergy else { Notifier.cancelEnergy(); return }
        let full = ref.addingTimeInterval(Double(Self.maxEnergy - remaining) * Self.regenSeconds)
        Notifier.scheduleEnergyFull(at: full)
    }

    // MARK: Level / XP / goal

    var level: Int { Int(Double(data.xp / 40).squareRoot()) + 1 }
    var levelProgress: Double {
        let lo = (level - 1) * (level - 1) * 40, hi = level * level * 40
        return Double(data.xp - lo) / Double(max(1, hi - lo))
    }
    var todayCount: Int { data.goalDate == Self.dayString() ? data.goalCount : 0 }

    // MARK: Words / spaced repetition (FSRS) / mastery

    static func pk(_ lang: Lang, _ id: String) -> String { "\(lang.rawValue).\(id)" }

    func recordWord(_ w: Word, lang: Lang, win: Bool, secs: Int, limit: Int, hints: Int, wrong: Int) {
        let k = Self.pk(lang, w.id)
        let today = Self.dayString()
        let grade = WordStat.grade(win: win, secs: secs, limit: limit, hints: hints, wrong: wrong)
        update { p in
            var ws = p.wordStats[k] ?? WordStat()
            ws.add(win: win, secs: secs, limit: limit, hints: hints, wrong: wrong)
            p.wordStats[k] = ws
            var pr = p.progress[k] ?? WordProgress()
            pr.review(rating: WordStat.rating(win: win, grade: grade))
            p.progress[k] = pr
            p.stats.hintsUsed += hints
            Self.markActive(&p, today)
            if win {
                p.stats.wordsFound += 1
                p.stats.currentWordStreak += 1
                p.stats.bestWordStreak = max(p.stats.bestWordStreak, p.stats.currentWordStreak)
                if hints == 0 { p.stats.fastestWin = min(p.stats.fastestWin, secs) }
                p.found.insert(k)
                p.xp += max(4, 10 - hints * 2)
                if p.goalDate != today { p.goalDate = today; p.goalCount = 0 }
                p.goalCount += 1
            } else {
                p.stats.wordsMissed += 1
                p.stats.currentWordStreak = 0
            }
        }
        checkAchievements()
    }

    /// Flashcard review: Good (3) or Again (1).
    func reviewResult(_ w: Word, lang: Lang, knew: Bool) {
        let k = Self.pk(lang, w.id)
        update { p in
            var pr = p.progress[k] ?? WordProgress()
            pr.review(rating: knew ? 3 : 1)
            if knew { p.xp += 5 }
            p.progress[k] = pr
            let today = Self.dayString()
            p.reviewCount = (p.reviewDate == today ? p.reviewCount : 0) + 1
            p.reviewDate = today
            Self.markActive(&p, today)
        }
        checkAchievements()
    }

    // MARK: Home plan, week strip

    static func markActive(_ p: inout Persisted, _ day: String) {
        guard !p.activeDays.contains(day) else { return }
        p.activeDays.append(day)
        if p.activeDays.count > 60 { p.activeDays.removeFirst(p.activeDays.count - 60) }
    }
    /// The last 7 calendar days (oldest first), each with its weekday letter and whether the player studied.
    var weekStrip: [(label: String, active: Bool, isToday: Bool)] {
        let cal = Calendar(identifier: .gregorian)
        let now = TrustedClock.now
        let f = DateFormatter(); f.locale = Locale(identifier: L10n.lang.speechCode); f.dateFormat = "EEEEE"
        return (0..<7).map { i in
            let d = cal.date(byAdding: .day, value: i - 6, to: now) ?? now
            let key = Self.dayString(d)
            return (f.string(from: d).uppercased(), data.activeDays.contains(key) || (key == Self.dayString() && todayCount > 0), i == 6)
        }
    }
    var activeDaysThisWeek: Int { weekStrip.filter(\.active).count }
    var reviewsToday: Int { data.reviewDate == Self.dayString() ? data.reviewCount : 0 }
    static let planReviewGoal = 5
    var planDailyDone: Bool { dailyDoneToday }
    var planReviewDone: Bool { reviewsToday >= Self.planReviewGoal || (dueWords.isEmpty && reviewsToday > 0) }
    var planGoalDone: Bool { todayCount >= data.settings.dailyGoal }
    var planComplete: Bool { planDailyDone && planReviewDone && planGoalDone }
    var planBonusClaimed: Bool { data.planBonusDate == Self.dayString() }
    static let planBonusCoins = 15
    func claimPlanBonus() {
        guard planComplete, !planBonusClaimed else { return }
        let today = Self.dayString()
        update { $0.coins += Self.planBonusCoins; $0.planBonusDate = today }
    }

    private func pool() -> [Word] { WordBank.playable(native: native, target: target) }
    var dueWords: [Word] {
        pool().filter { w in
            guard let pr = data.progress[Self.pk(target, w.id)] else { return false }
            return pr.due <= Date()
        }
    }
    var learningWords: [Word] { pool().filter { w in data.progress[Self.pk(target, w.id)].map { !$0.isMastered } ?? false } }
    var masteredWords: [Word] { pool().filter { data.progress[Self.pk(target, $0.id)]?.isMastered ?? false } }
    var foundWords: [Word] { pool().filter { data.found.contains(Self.pk(target, $0.id)) } }
    /// Days the memory of a word is expected to hold (FSRS stability).
    func memoryDays(_ w: Word) -> Int? {
        guard let s = data.progress[Self.pk(target, w.id)]?.stability, s > 0 else { return nil }
        return max(1, Int(s.rounded()))
    }

    func stat(_ w: Word) -> WordStat? { data.wordStats[Self.pk(target, w.id)] }
    func mastery(_ w: Word) -> Mastery? { stat(w)?.mastery }
    /// Words of the current course in one mastery bucket, most telling first.
    func words(in m: Mastery) -> [Word] {
        let list = pool().compactMap { w -> (Word, WordStat)? in
            guard let st = stat(w), st.mastery == m else { return nil }
            return (w, st)
        }
        switch m {
        case .easy: return list.sorted { $0.1.avgSecs < $1.1.avgSecs }.map(\.0)
        case .effort: return list.sorted { $0.1.score < $1.1.score }.map(\.0)
        case .hard: return list.sorted { $0.1.last > $1.1.last }.map(\.0)
        }
    }
    /// Sampling weight for adaptive practice: hard words surface often, mastered ones rarely, due reviews get a boost.
    func adaptiveWeight(_ w: Word) -> Double {
        var x: Double
        switch mastery(w) {
        case .hard: x = 3.0
        case .effort: x = 1.8
        case .easy: x = 0.35
        case nil: x = 1.0                // never seen: keep introducing new words
        }
        if let pr = data.progress[Self.pk(target, w.id)], pr.due <= Date() { x *= 1.5 }
        return x
    }
    func masteryCount(_ m: Mastery) -> Int { pool().filter { stat($0)?.mastery == m }.count }

    // MARK: Placement

    /// Difficulty suggested by the placement test result.
    var suggestedDifficulty: Difficulty {
        switch data.settings.placement {
        case "A1", "A2": return .easy
        case "B1", "": return .normal
        default: return .hard
        }
    }

    // MARK: Matches

    func recordRound() { update { $0.stats.roundsPlayed += 1 } }

    func recordMatch(mode: GameMode, won: Bool, points: Int, rounds: Int) {
        let coins = points / 10 + (won ? 10 : 2)
        update { p in
            p.stats.gamesPlayed += 1
            p.stats.totalPoints += points
            if won { p.stats.wins += 1; if mode == .solo { p.stats.soloWins += 1 } }
            if mode == .party { p.stats.partyGames += 1 }
            p.coins += coins
            p.xp += won ? 25 : 10
        }
        checkAchievements()
    }

    func recordSpeed(score: Int) {
        update { p in
            p.stats.gamesPlayed += 1
            p.stats.bestSpeed = max(p.stats.bestSpeed, score)
            p.coins += score * 2
            p.xp += 10 + score
        }
        checkAchievements()
    }

    // MARK: Daily word, streak and freezes

    static func dayString(_ d: Date = TrustedClock.now) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); return f.string(from: d)
    }
    static func daysBetween(_ a: String, _ b: String) -> Int? {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        guard let da = f.date(from: a), let db = f.date(from: b) else { return nil }
        return Calendar(identifier: .gregorian).dateComponents([.day], from: da, to: db).day
    }
    var dailyDoneToday: Bool { data.daily.lastDate == Self.dayString() }
    var hasFreeze: Bool { data.premium || data.freezes > 0 }

    /// Days since the last daily word (1 = yesterday).
    private var gapDays: Int? { data.daily.lastDate.isEmpty ? nil : Self.daysBetween(data.daily.lastDate, Self.dayString()) }
    /// Streak as the player should see it: a missed day is forgiven while a freeze is available.
    var currentStreak: Int {
        guard data.daily.lastWon, let gap = gapDays else { return 0 }
        if gap <= 1 { return data.daily.streak }
        if gap == 2 && hasFreeze { return data.daily.streak }
        return 0
    }
    /// True when yesterday was missed and a freeze will save the streak.
    var streakAtRisk: Bool { data.daily.lastWon && gapDays == 2 && hasFreeze }

    func buyFreeze() -> Bool {
        guard !data.premium, data.freezes < Catalog.maxFreezes, data.coins >= Catalog.freezePrice else { return false }
        update { $0.coins -= Catalog.freezePrice; $0.freezes += 1 }
        return true
    }

    func recordDaily(win: Bool, share: String, result: ChallengeResult) {
        let today = Self.dayString()
        let gap = gapDays
        let premium = data.premium
        update { p in
            p.stats.dailyPlayed += 1
            Self.markActive(&p, today)
            if win {
                var alive = false
                if p.daily.lastWon, let g = gap {
                    if g <= 1 { alive = true }
                    else if g == 2 { if premium { alive = true } else if p.freezes > 0 { p.freezes -= 1; alive = true } }
                }
                p.daily.streak = alive ? p.daily.streak + 1 : 1
                p.daily.best = max(p.daily.best, p.daily.streak)
                p.coins += 20
                p.xp += 20
            } else { p.daily.streak = 0 }
            p.daily.lastDate = today; p.daily.lastWon = win; p.daily.lastShare = share
            var mine = result; mine.mine = true
            p.dailyHistory.removeAll { $0.day == mine.day && $0.lang == mine.lang }
            p.dailyHistory.append(mine)
            if p.dailyHistory.count > 120 { p.dailyHistory.removeFirst(p.dailyHistory.count - 120) }
        }
        checkAchievements()
        submitToLeaderboard(result)
    }

    // MARK: Online (global leaderboard + duels)

    var joinedLeaderboard: Bool { !data.settings.leaderboardName.isEmpty }

    func joinLeaderboard(name: String) {
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
        guard !n.isEmpty else { return }
        update { $0.settings.leaderboardName = n }
    }

    func leaveLeaderboard() { update { $0.settings.leaderboardName = ""; $0.onlineDuels = [] } }

    /// Fire-and-forget: uploads a finished daily word if the player joined (the server keeps the first result per day).
    func submitToLeaderboard(_ r: ChallengeResult) {
        guard OnlineConfig.isConfigured, joinedLeaderboard else { return }
        let name = data.settings.leaderboardName
        Task { try? await Online.submitDaily(r, name: name) }
    }

    func isBlocked(_ pid: String?) -> Bool { pid.map { data.blocked.contains($0) } ?? false }
    func block(_ pid: String) { update { if !$0.blocked.contains(pid) { $0.blocked.append(pid) } } }
    func unblockAll() { update { $0.blocked = [] } }

    func rememberDuel(_ code: String) {
        update { p in
            p.onlineDuels.removeAll { $0 == code }
            p.onlineDuels.insert(code, at: 0)
            if p.onlineDuels.count > 12 { p.onlineDuels.removeLast(p.onlineDuels.count - 12) }
        }
    }

    // MARK: Friends (serverless challenge codes)

    enum FriendImport { case added(ChallengeResult), invalid, duplicate }

    func importFriend(from text: String) -> FriendImport {
        guard let r = ChallengeCode.decode(text) else { return .invalid }
        if data.friendResults.contains(where: { $0.name.lowercased() == r.name.lowercased() && $0.day == r.day && $0.lang == r.lang }) { return .duplicate }
        update { p in
            p.friendResults.append(r)
            if p.friendResults.count > 400 { p.friendResults.removeFirst(p.friendResults.count - 400) }
        }
        return .added(r)
    }
    func removeFriend(named name: String) { update { $0.friendResults.removeAll { $0.name == name } } }

    // MARK: Achievements / shop

    func checkAchievements() {
        var newly: [Achievement] = []
        for a in Catalog.achievements where !data.achievements.contains(a.id) && a.test(data) { newly.append(a) }
        guard !newly.isEmpty else { return }
        update { p in newly.forEach { p.achievements.insert($0.id); p.coins += 15 } }
        toast = "\(newly[0].emoji) \(L("toast.achievement", newly[0].title))"
        Haptics.success()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3)); self.toast = nil
        }
    }

    func buy(_ s: Skin) -> Bool {
        guard !data.owned.contains(s.id), data.coins >= s.price else { return false }
        update { $0.coins -= s.price; $0.owned.insert(s.id) }
        return true
    }
    func equip(_ s: Skin) {
        guard data.owned.contains(s.id) else { return }
        update { switch s.kind { case .color: $0.color = s.id; case .hat: $0.hat = s.id; case .face: $0.face = s.id } }
    }

    func setPremium(_ on: Bool) {
        if Self.ownerPremium { return }          // owner build: StoreKit refreshes must not switch Premium off
        if data.premium != on { update { $0.premium = on } }
    }

    func resetAll() {
        let keep = data.settings
        let premium = data.premium
        update { $0 = Persisted(); $0.settings = keep; $0.premium = premium }
        Notifier.cancelEnergy()
    }
}
