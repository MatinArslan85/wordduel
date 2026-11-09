import SwiftUI

struct PlayerState: Identifiable {
    let id: Int
    var name: String
    var isBot = false
    var score = 0       // current round
    var roundWins = 0
    var total = 0
}

struct TurnLog: Identifiable {
    let id = UUID()
    let player: Int
    let word: String
    let pts: Int
}

struct Current {
    let word: Word
    let native: Lang
    let target: Lang
    let style: ClueStyle            // the style actually used for this word (cloze/definition can fall back to translation)
    var shown: Set<Int>
    var hinted: Set<Int> = []
    var hints = 0
    var wrongGuesses = 0
    var answer: String { word.answer(target) }
    var chars: [Character] { Array(answer) }
    var letterCount: Int { word.letters(target) }
    var usesDefinition: Bool { style == .definition }
    var usesPicture: Bool { style == .picture }
    var usesCloze: Bool { style == .cloze }
    var usesAudio: Bool { style == .audio }
    /// Sentence with a blank (cloze rounds).
    var clozeText: String? { usesCloze ? word.cloze(target) : nil }
    /// Text shown to the player as the clue.
    var prompt: String {
        switch style {
        case .definition: return word.definition(target)
        case .picture: return word.emoji
        case .cloze: return word.cloze(target) ?? word.clue(native)
        case .audio: return ""
        case .translation: return word.clue(native)
        }
    }
}

struct TurnResult {
    enum Why { case solved, time, skipped }
    let word: Word
    let target: Lang
    let player: Int
    let win: Bool
    let pts: Int
    let secs: Int
    let hints: Int
    let why: Why
    let say: String
    var answer: String { word.answer(target) }
}

enum Phase { case ready, playing, result, roundEnd, matchEnd }

@Observable
final class GameEngine {
    let config: GameConfig
    let store: AppStore

    var players: [PlayerState] = []
    var phase: Phase = .ready
    var round = 1
    var played = 0
    var startTurn = 0
    var deck: [Word] = []
    var totalTurns = 0
    var cur: Current?
    var left = 0
    var timeLimit = 60
    var result: TurnResult?
    var log: [TurnLog] = []
    var feedback = ""
    var shakeTick = 0
    var mood: TutuMood = .normal
    var usedWords: Set<String> = []

    // Truth/dare
    var tdHist: [Int: [TaskKind]] = [:]
    var loser = 0
    var tie = false
    var roundWinner: Int?
    var taskText: String?
    var taskKind: TaskKind?
    var tdPicked = false

    // Speed
    var speedFound = 0
    var speedSkipped = 0
    var speedFlash: String?
    private var speedQueue: [Word] = []
    private var speedWordStart = 60
    private let speedWordLimit = 30     // per-word time budget used to grade speed-mode words

    // Match end
    var matchWinner: Int?
    var coinsEarned = 0
    var shareText = ""
    var dailyWon = false
    var dailyNumber = 0
    var recorded = false
    var stoppedForEnergy = false
    var wordsFoundThisGame: [Word] = []
    var wordsMissedThisGame: [Word] = []
    var onlineScore = 0
    var onlineFound = 0

    private var botTask: Task<Void, Never>?
    /// Wall-clock deadline of the current word (or of the whole speed run): the countdown survives suspension and cannot be paused.
    private var endsAt: ContinuousClock.Instant = .now
    /// True until the first word of the game is shown: leaving now refunds the energy point.
    private(set) var refundable = true
    var canRefundEnergy: Bool { refundable && config.mode.costsEnergy && round == 1 }

    var native: Lang { config.native }
    var target: Lang { config.target }

    init(config: GameConfig, store: AppStore) {
        self.config = config
        self.store = store
        switch config.mode {
        case .solo:
            players = [PlayerState(id: 0, name: config.names.first ?? L("you")), PlayerState(id: 1, name: "Tutu", isBot: true)]
        case .speed, .daily, .online:
            players = [PlayerState(id: 0, name: config.names.first ?? L("you"))]
        default:
            players = config.names.enumerated().map { PlayerState(id: $0.offset, name: $0.element) }
        }
        for i in players.indices { tdHist[i] = [] }
        switch config.mode {
        case .speed: startSpeed()
        case .daily: startDaily()
        default: startRound(charge: false)   // round 1 was already paid for when the game was launched
        }
    }

    // MARK: Derived
    var difficulty: Difficulty { config.difficulty }
    var playerIndex: Int { players.isEmpty ? 0 : (startTurn + played) % players.count }
    var currentPlayer: PlayerState { players[playerIndex] }
    var isBotTurn: Bool { currentPlayer.isBot }
    var needsTasks: Bool { config.mode.hasTasks }
    var isLastRound: Bool { round >= config.rounds }
    var turnSeconds: Int { max(10, Int((Double(config.mode == .daily ? 90 : difficulty.time) * config.timeScale).rounded())) }

    var points: Int {
        guard let c = cur else { return 0 }
        return max(5, 10 + Int((90.0 * Double(left) / Double(max(1, timeLimit))).rounded()) - c.hints * difficulty.hintCost)
    }

    /// Definition and picture games only draw words that have a definition / picture (falls back to everything when too few exist).
    private var pool: [Word] {
        let all = WordBank.playable(native: native, target: target)
        guard config.clue == .definition || config.clue == .picture else { return all }
        let own = WordBank.playable(native: native, target: target, style: config.clue)
        return own.count >= 12 ? own : all
    }

    /// Adaptive practice only makes sense when one person owns the learning history.
    private var adaptive: Bool { config.adaptive && (config.mode == .solo || config.mode == .speed) }
    private func ordered(_ words: [Word]) -> [Word] {
        adaptive ? weightedOrder(words, weight: { store.adaptiveWeight($0) }) : words.shuffled()
    }

    // MARK: Setup
    private func startRound(charge: Bool) {
        // Every round costs one energy point. Round 1 is charged by the caller (never in init: init must be side-effect free).
        if charge { store.spendEnergy(); store.recordRound() }
        for i in players.indices { players[i].score = 0 }
        startTurn = (round - 1) % players.count
        played = 0
        log = []
        totalTurns = config.perPlayer * players.count
        buildDeck()
        phase = .ready
        result = nil
        scheduleBotIfNeeded()
    }

    private func buildDeck() {
        let allowed = difficulty.levels
        func candidates(_ levels: Bool, _ cat: Bool) -> [Word] {
            pool.filter { w in
                !usedWords.contains(w.id)
                && (levels ? allowed.contains(w.lengthLevel(target)) : true)
                && (cat ? (config.category == nil || w.category == config.category) : true)
            }
        }
        if let ids = config.forcedDeck {           // online duel: both players get exactly the same words
            deck = ids.compactMap { WordBank.word(id: $0) }
            totalTurns = deck.count
            return
        }
        var p = candidates(true, true)
        if p.count < totalTurns { usedWords.removeAll(); p = candidates(true, true) }
        var d = Array(ordered(p).prefix(totalTurns))
        if config.category != nil {
            // A chosen category is never mixed with others: widen the difficulty filter inside it, then shorten the round.
            if d.count < totalTurns { for w in ordered(candidates(false, true)) where !d.contains(w) && d.count < totalTurns { d.append(w) } }
            let per = max(1, players.count)
            if d.count < totalTurns { totalTurns = max(per, d.count - d.count % per); d = Array(d.prefix(totalTurns)) }
            if d.isEmpty { d = Array(ordered(candidates(false, false)).prefix(totalTurns)) }
        } else {
            for (lv, ct) in [(false, true), (true, false), (false, false)] where d.count < totalTurns {
                for w in ordered(candidates(lv, ct)) where !d.contains(w) && d.count < totalTurns { d.append(w) }
            }
        }
        deck = d
        d.forEach { usedWords.insert($0.id) }
    }

    private func startSpeed() {
        timeLimit = 60
        left = 60
        let allowed = difficulty.levels
        var list = pool.filter { allowed.contains($0.lengthLevel(target)) && (config.category == nil || $0.category == config.category) }
        if list.count < 10 { list = pool }
        speedQueue = Array(ordered(list).reversed())      // popLast() yields the highest-priority word first
        phase = .ready
    }

    private func startDaily() {
        timeLimit = 90
        // Same word for everyone learning this language, whatever their native language (so friends can compare).
        let list = WordBank.all.filter { (3...Word.maxLetters).contains($0.letters(target)) && ["A1", "A2", "B1"].contains($0.level) }
        let idx = Self.dailyIndex(count: list.count)
        dailyNumber = Self.dayNumber()
        deck = [list[idx]]
        totalTurns = 1
        phase = .ready
    }

    static func dayNumber(_ date: Date = TrustedClock.now) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 0)
        return max(0, cal.dateComponents([.day], from: start, to: date).day ?? 0) + 1
    }

    static func dailyIndex(count n: Int, date: Date = TrustedClock.now) -> Int {
        guard n > 0 else { return 0 }
        func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
        var step = 37
        while gcd(step, n) != 1 { step += 1 }
        return (dayNumber(date) * step) % n
    }

    // MARK: Turn flow
    func beginTurn() {
        let word: Word
        if config.mode == .speed {
            guard let w = speedQueue.popLast() else { return endSpeed() }
            word = w
        } else {
            guard played < deck.count else { return }
            word = deck[played]
        }
        startWord(word)
        if config.mode != .speed {
            timeLimit = turnSeconds
            left = timeLimit
        }
        refundable = false
        endsAt = .now + .seconds(left)
        phase = .playing
        mood = .normal
    }

    private func effectiveStyle(for word: Word) -> ClueStyle {
        switch config.clue {
        case .definition: return word.hasDefinition(target) ? .definition : .translation
        case .picture: return word.hasPicture ? .picture : .translation
        case .cloze: return word.hasCloze(target) ? .cloze : .translation
        case .audio, .translation: return config.clue
        }
    }

    private func startWord(_ word: Word) {
        let chars = Array(word.answer(target))
        let letterIdx = chars.indices.filter { chars[$0].isLetter || chars[$0].isNumber }
        let n = letterIdx.count
        let reveal = max(0, min(n - 1, (n <= 5 ? 1 : 2) + difficulty.revealBonus))
        cur = Current(word: word, native: native, target: target, style: effectiveStyle(for: word), shown: Set(letterIdx.shuffled().prefix(reveal)))
        feedback = ""
        speedWordStart = left
    }

    func tick() {
        guard phase == .playing else { return }
        let d = endsAt - ContinuousClock.now
        let remaining = Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
        let newLeft = max(0, Int(remaining.rounded(.up)))
        let changed = newLeft != left
        left = newLeft
        if changed, left <= 10, left > 0 { SFX.play(.tick); Haptics.tick() }
        if left <= 0 {
            if config.mode == .speed { endSpeed() } else { finish(win: false, why: .time) }
        }
    }

    /// Test hook: pretends `seconds` have passed.
    func debugAdvance(seconds: Int) { endsAt -= .seconds(seconds); tick() }

    func submit(_ text: String) {
        guard phase == .playing, let c = cur else { return }
        let g = fold(text)
        guard !g.isEmpty else { return }
        let correct = config.strict ? c.word.acceptedStrict(target).contains(foldKeepingAccents(text)) : c.word.accepted(target).contains(g)
        if correct {
            if config.mode == .speed {
                speedFound += 1
                players[0].score = speedFound
                wordsFoundThisGame.append(c.word)
                store.recordWord(c.word, lang: target, win: true, secs: max(1, speedWordStart - left), limit: speedWordLimit, hints: 0, wrong: c.wrongGuesses)
                SFX.play(.ok); Haptics.success()
                speedFlash = "+1 ✓ \(c.answer)"
                nextSpeedWord()
            } else { finish(win: true, why: .solved) }
        } else {
            SFX.play(.bad); Haptics.error()
            cur?.wrongGuesses += 1
            shakeTick += 1
            mood = .oops
            feedback = g.count != fold(c.answer).count ? L("fb.length", c.letterCount) : L("fb.wrong")
        }
    }

    var canHint: Bool {
        guard let c = cur, config.mode != .speed else { return false }
        return hiddenIndices(c).count > 1
    }
    private func hiddenIndices(_ c: Current) -> [Int] {
        c.chars.indices.filter { (c.chars[$0].isLetter || c.chars[$0].isNumber) && !c.shown.contains($0) && !c.hinted.contains($0) }
    }
    func useHint() {
        guard canHint, var c = cur, let i = hiddenIndices(c).randomElement() else { return }
        c.hinted.insert(i); c.hints += 1
        cur = c
        Haptics.tap()
    }

    func giveUp() {
        if config.mode == .speed {
            speedSkipped += 1
            if let c = cur {
                wordsMissedThisGame.append(c.word)
                store.recordWord(c.word, lang: target, win: false, secs: max(1, speedWordStart - left), limit: speedWordLimit, hints: 0, wrong: c.wrongGuesses)
            }
            speedFlash = L("skipped")
            nextSpeedWord()
        } else { finish(win: false, why: .skipped) }
    }

    private func nextSpeedWord() {
        guard let w = speedQueue.popLast() else { return endSpeed() }
        startWord(w)
        mood = .happy
    }

    private func finish(win: Bool, why: TurnResult.Why) {
        guard let c = cur else { return }
        let p = playerIndex
        let pts = win ? points : 0
        let secs = timeLimit - left
        players[p].score += pts
        log.append(TurnLog(player: p, word: c.answer, pts: pts))
        let say = win ? L("win.\(Int.random(in: 1...5))") : L("lose.\(Int.random(in: 1...4))")
        result = TurnResult(word: c.word, target: target, player: p, win: win, pts: pts, secs: secs, hints: c.hints, why: why, say: say)
        if !players[p].isBot {
            win ? wordsFoundThisGame.append(c.word) : wordsMissedThisGame.append(c.word)
            store.recordWord(c.word, lang: target, win: win, secs: secs, limit: timeLimit, hints: c.hints, wrong: c.wrongGuesses)
        }
        win ? SFX.play(.ok) : SFX.play(.end)
        win ? Haptics.success() : Haptics.warning()
        mood = win ? .happy : .sad
        played += 1
        phase = .result
        if config.mode == .daily { finishDaily(win: win, c: c, secs: secs) }
    }

    func next() {
        if config.mode == .daily { phase = .matchEnd; return }
        if played >= totalTurns { endRound(); return }
        phase = .ready
        mood = .normal
        scheduleBotIfNeeded()
    }

    // MARK: Bot (Tutu)
    private func scheduleBotIfNeeded() {
        botTask?.cancel()
        guard phase == .ready, isBotTurn, played < deck.count else { return }
        botTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard let self, !Task.isCancelled, self.phase == .ready, self.isBotTurn else { return }
            self.botPlay()
        }
    }

    private func botPlay() {
        let word = deck[played]
        timeLimit = turnSeconds
        var skill = difficulty.botSkill
        if word.lengthLevel(target) == 3 { skill -= 0.12 }
        if word.lengthLevel(target) == 1 { skill += 0.08 }
        let win = Double.random(in: 0...1) < skill
        let used = Int.random(in: 6...max(7, Int(Double(timeLimit) * 0.75)))
        left = timeLimit - used
        cur = Current(word: word, native: native, target: target, style: .translation, shown: [])
        finish(win: win, why: win ? .solved : .time)
        mood = win ? .happy : .sad
    }

    // MARK: Round end
    private func endRound() {
        if config.mode == .online { endOnline(); return }
        for i in players.indices { players[i].total += players[i].score }
        let top = players.map(\.score).max() ?? 0
        let winners = players.filter { $0.score == top }
        tie = winners.count > 1
        roundWinner = tie ? nil : winners[0].id
        if let w = roundWinner { players[w].roundWins += 1 }
        let low = players.map(\.score).min() ?? 0
        let losers = players.filter { $0.score == low && $0.id != roundWinner }
        loser = (losers.randomElement() ?? players.first(where: { $0.id != roundWinner }) ?? players[0]).id
        if tie && players.count == 2 { loser = Int.random(in: 0..<2) }
        if config.mode != .speed, log.filter({ $0.player == 0 && $0.pts > 0 }).count == config.perPlayer, !players[0].isBot {
            store.update { $0.stats.perfectRounds += 1 }
        }
        taskText = nil; taskKind = nil; tdPicked = false
        phase = .roundEnd
        mood = .happy
        SFX.play(.win)
    }

    struct TDRule { var truth = true, dare = true; var note = ""; var lock = "" }
    func allowedTD(_ p: Int) -> TDRule {
        let h = tdHist[p] ?? []
        let name = players[p].name
        guard let first = h.first else { return TDRule() }
        if h.count == 1 {
            let o: TaskKind = first == .truth ? .dare : .truth
            return TDRule(truth: o == .truth, dare: o == .dare, note: L("td.note.diff", name, first.title), lock: L("td.lock.prev"))
        }
        return TDRule(truth: first == .truth, dare: first == .dare, note: L("td.note.first", name, first.title), lock: L("td.lock.first"))
    }

    func pickTask(_ kind: TaskKind) {
        let rule = allowedTD(loser)
        guard !tdPicked, (kind == .truth ? rule.truth : rule.dare) else { return }
        tdPicked = true
        tdHist[loser, default: []].append(kind)
        taskKind = kind
        taskText = TaskBank.tasks(kind: kind, pack: config.pack, custom: store.data.customTasks, lang: native).randomElement() ?? L("td.free")
        Haptics.tap()
    }

    func nextRound() {
        if needsTasks && !tdPicked { return }
        if isLastRound { endMatch(); return }
        // The next round costs one energy; stop gracefully if none is left.
        guard store.energy >= 1 else { stoppedForEnergy = true; endMatch(); return }
        round += 1
        startRound(charge: true)
    }

    // MARK: Match end
    private func endMatch() {
        guard !recorded else { return }
        recorded = true
        let sorted = players.sorted { ($0.roundWins, $0.total) > ($1.roundWins, $1.total) }
        if sorted.count > 1, sorted[0].roundWins == sorted[1].roundWins, sorted[0].total == sorted[1].total {
            matchWinner = nil
        } else { matchWinner = sorted[0].id }
        let human = players.first(where: { !$0.isBot })!
        let won = matchWinner == human.id
        let pts = config.mode == .party || config.mode == .duel ? players.map(\.total).reduce(0, +) / players.count : human.total
        store.recordMatch(mode: config.mode, won: won, points: pts, rounds: config.rounds)
        coinsEarned = pts / 10 + (won ? 10 : 2)
        phase = .matchEnd
        mood = won || config.mode == .duel || config.mode == .party ? .happy : .sad
        SFX.play(.win)
    }

    private func endOnline() {
        guard !recorded else { return }
        recorded = true
        onlineScore = players[0].score
        onlineFound = log.filter { $0.pts > 0 }.count
        store.recordMatch(mode: .online, won: false, points: onlineScore, rounds: 1)
        if let code = config.duelCode { store.rememberDuel(code) }
        coinsEarned = onlineScore / 10 + 2
        phase = .matchEnd
        mood = .happy
        SFX.play(.win)
    }

    private func endSpeed() {
        guard !recorded else { return }
        recorded = true
        phase = .matchEnd
        coinsEarned = speedFound * 2
        store.recordSpeed(score: speedFound)
        SFX.play(.win)
        mood = speedFound >= 8 ? .happy : .normal
    }

    private func finishDaily(win: Bool, c: Current, secs: Int) {
        guard !recorded else { return }
        recorded = true
        dailyWon = win
        let tiles = c.chars.indices.map { i -> String in
            guard c.chars[i].isLetter || c.chars[i].isNumber else { return "▫️" }
            return c.shown.contains(i) ? "🟦" : (c.hinted.contains(i) ? "🟨" : (win ? "🟩" : "⬜"))
        }.joined()
        let result = ChallengeResult(name: config.names.first ?? "Me", day: dailyNumber, lang: target.rawValue, win: win, secs: secs, hints: c.hints)
        shareText = "WordDuel 🦜 \(target.flag) #\(dailyNumber)\n\(win ? "✅" : "❌") · ⏱ \(secs)s · 💡 \(c.hints)\n\(tiles)\n🔑 \(ChallengeCode.encode(result))"
        store.recordDaily(win: win, share: shareText, result: result)
        coinsEarned = win ? 20 : 0
    }

    func stop() { botTask?.cancel() }
}
