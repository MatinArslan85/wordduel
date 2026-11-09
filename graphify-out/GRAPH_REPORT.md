# Graph Report - SozOyunu  (2026-11-09)

## Corpus Check
- 54 files · ~63,380 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 20 file(s) not represented in the graph (top: .strings 7, .tsv 3, .plist 2)
- WARNING: 20 of 74 files seen (27%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 1183 nodes · 2856 edges · 74 communities (59 shown, 15 thin omitted)
- Extraction: 82% EXTRACTED · 18% INFERRED · 0% AMBIGUOUS · INFERRED: 514 edges (avg confidence: 0.85)
- Token cost: 182,344 input · 0 output

## Community Hubs (Navigation)
- Online Leaderboard & Duels
- Persisted Store Keys
- AppStore State & Streaks
- Sentences & Strings Data
- Background Tasks & Services
- Core Codable Models
- Auth Form Views
- Clue Styles
- Account API
- Friend Challenge Codes
- GameEngine Core
- Localization & Config
- Pronunciation Coach
- Word Categories
- UI Components & Energy
- Account & Course Views
- Store Mutations
- Premium & Friends Views
- Buttons & Match End
- Languages
- Animations & Effects
- Round/Turn Lifecycle
- Turn Flow & Speed Mode
- Learn Tab & Dictionary
- Game Modes
- Word Mastery
- Truth/Dare Task Bank
- Progress Recording
- Energy Economy
- Placement Test
- Siri Shortcuts & Intents
- Current Word Clues
- Difficulty Levels
- Shared Widget Snapshot
- Game Flow Screen
- Energy Rewards
- Match Setup
- Haptics & Shop
- Supabase Keepalive CI
- iOS Build CI
- WordBank Loader
- Answer Matching
- Home Widgets
- Web Game Turn Engine
- Turn Results
- Widget Timeline
- Web Truth/Dare & Legal
- Web Round Flow
- Backend & Privacy Model
- Task Packs
- Web Answer Check & Sound
- Energy & Premium Rules
- Daily Word
- Tutu SVG Renderer
- Energy Widget View
- Web Game Start
- Scoring & Architecture
- Söz Duel Vision & Mascot
- Cloze Sentences
- Game Phases
- App Icon Art
- Player Colors
- Next Step Hints
- Roadmap Milestones
- Spaced Repetition (FSRS)
- QA Report & Roadmap
- Intent Router
- Category Purity Issue
- Dynamic Type Issue
- Placement Test Plan
- Cloze Roadmap Item
- Widgets Roadmap Item

## God Nodes (most connected - your core abstractions)
1. `AppStore` - 126 edges
2. `L()` - 125 edges
3. `GameEngine` - 81 edges
4. `Lang` - 81 edges
5. `Keys` - 68 edges
6. `Word` - 66 edges
7. `Persisted` - 40 edges
8. `WordCategory` - 39 edges
9. `Card` - 39 edges
10. `GameMode` - 32 edges

## Surprising Connections (you probably didn't know these)
- `TUTU_SVG inline mascot markup` --semantically_similar_to--> `Tutu parrot mascot SVG`  [INFERRED] [semantically similar]
  index.html → mascot/tutu.svg
- `tutuMood()` --references--> `Tutu mood eye states (normal/happy/sad) and wing groups`  [INFERRED]
  index.html → mascot/tutu.svg
- `points() speed-based scoring` --semantically_similar_to--> `GameEngine ~480-line class; points formula duplicated in Swift and SQL`  [AMBIGUOUS] [semantically similar]
  index.html → ios/docs/QA_REPORT.md
- `Answer matching via fold() ignoring case, accents, spaces` --semantically_similar_to--> `norm() answer normalisation`  [INFERRED] [semantically similar]
  ios/docs/ROADMAP.md → index.html
- `Game modes (Duel, Party, vs Tutu, Speed, Word of the day)` --references--> `Tutu parrot mascot SVG`  [INFERRED]
  ios/docs/ROADMAP.md → mascot/tutu.svg

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Söz Duel web turn lifecycle** — index_prepturn, index_beginturn, index_submitguess, index_usehint, index_giveup, index_finish, index_nextturn [EXTRACTED 1.00]
- **Round-end truth-or-dare penalty flow** — index_endround, index_setuptd, index_allowedtd, index_picktd, index_truths, index_dares, index_truth_or_dare_penalty [EXTRACTED 1.00]
- **WordDuel online backend and privacy model** — ios_docs_roadmap_supabase_backend, ios_docs_privacy_anonymous_identifier, ios_docs_privacy_eu_data_storage, ios_docs_qa_report_backend_risks, ios_docs_terms_nickname_moderation [INFERRED 0.85]

## Communities (74 total, 15 thin omitted)

### Community 0 - "Online Leaderboard & Duels"
Cohesion: 0.06
Nodes (40): BoardRow, .id, DuelInfo, DuelState, .finished, .iAmHost, .id, .myScore (+32 more)

### Community 1 - "Persisted Store Keys"
Cohesion: 0.03
Nodes (62): Keys, account, achievements, activeDays, adaptive, autoSpeak, blocked, box (+54 more)

### Community 2 - "AppStore State & Streaks"
Cohesion: 0.07
Nodes (30): AppStore, .activeDaysThisWeek, .currentStreak, .dailyDoneToday, .dueWords, .energyEarnedToday, .foundWords, .gapDays (+22 more)

### Community 3 - "Sentences & Strings Data"
Cohesion: 0.08
Nodes (11): Foundation, Sentences, Strings, FSRS, weightedOrder(), Legal, .privacyURL, .termsURL (+3 more)

### Community 4 - "Background Tasks & Services"
Cohesion: 0.07
Nodes (10): AudioToolbox, BackgroundTasks, DiagnosticsCollector, DuelWatcher, PremiumStore, Speech, SozDuelApp, MetricKit (+2 more)

### Community 5 - "Core Codable Models"
Cohesion: 0.10
Nodes (20): TaskItem, Achievement, .desc, .title, AppSettings, .learningCourses, Catalog, DailyState (+12 more)

### Community 6 - "Auth Form Views"
Cohesion: 0.07
Nodes (25): .body, AuthView, .canSubmit, .passValid, .userValid, Field, confirm, pass (+17 more)

### Community 7 - "Clue Styles"
Cohesion: 0.11
Nodes (19): ClueStyle, audio, cloze, definition, .id, .info, picture, .title (+11 more)

### Community 8 - "Account API"
Cohesion: 0.14
Nodes (7): AccountAPI, CourseBlob, MetaBlob, Pulled, Session, .body, .body

### Community 9 - "Friend Challenge Codes"
Cohesion: 0.10
Nodes (16): ChallengeCode, ChallengeResult, .points, .rankKey, FriendImport, added, duplicate, invalid (+8 more)

### Community 10 - "GameEngine Core"
Cohesion: 0.09
Nodes (14): GameEngine, .adaptive, .canRefundEnergy, .currentPlayer, .difficulty, .isBotTurn, .isLastRound, .native (+6 more)

### Community 11 - "Localization & Config"
Cohesion: 0.16
Nodes (14): L(), L10n, GameConfig, PlayTab, .body, .dailyCard, .nextStep, .onlineCard (+6 more)

### Community 12 - "Pronunciation Coach"
Cohesion: 0.13
Nodes (11): AVFoundation, PronounceButton, .body, PronunciationCoach, State, denied, idle, listening (+3 more)

### Community 13 - "Word Categories"
Cohesion: 0.08
Nodes (26): WordCategory, actions, animals, body, city, clothes, describing, .emoji (+18 more)

### Community 14 - "UI Components & Energy"
Cohesion: 0.12
Nodes (18): Chip, .body, EnergyPill, .body, EnergySheet, formatCountdown(), LangPair, .body (+10 more)

### Community 15 - "Account & Course Views"
Cohesion: 0.16
Nodes (15): AccountPromo, AccountView, AddCourseSheet, CourseStrip, .body, PressStyle, View, AchievementsView (+7 more)

### Community 16 - "Store Mutations"
Cohesion: 0.11
Nodes (5): Notifier, .body, .friendList, SettingsView, .body

### Community 17 - "Premium & Friends Views"
Cohesion: 0.10
Nodes (10): PremiumView, .body, HowToPlayView, .body, LegalLinks, .body, LegalView, .body (+2 more)

### Community 18 - "Buttons & Match End"
Cohesion: 0.13
Nodes (18): .body, BigButton, .body, MatchEndView, .body, .daily, .speed, .versus (+10 more)

### Community 19 - "Languages"
Cohesion: 0.12
Nodes (16): Lang, az, de, .device, en, es, .flag, fr (+8 more)

### Community 20 - "Animations & Effects"
Cohesion: 0.13
Nodes (4): Shake, .animatableData, PlayView, .body

### Community 21 - "Round/Turn Lifecycle"
Cohesion: 0.15
Nodes (8): TurnLog, Kind, bad, end, ok, tick, win, SFX

### Community 22 - "Turn Flow & Speed Mode"
Cohesion: 0.20
Nodes (6): fold(), foldKeepingAccents(), Word, .hasDefinition, .hasPicture, .posKey

### Community 23 - "Learn Tab & Dictionary"
Cohesion: 0.16
Nodes (9): .pool, DictionaryTab, .body, LearnView, .body, ReviewTab, WordList, .body (+1 more)

### Community 24 - "Game Modes"
Cohesion: 0.12
Nodes (17): GameMode, .color, .costsEnergy, daily, duel, .emoji, .hasTasks, .id (+9 more)

### Community 25 - "Word Mastery"
Cohesion: 0.17
Nodes (13): Mastery, .color, .detail, easy, effort, .emoji, hard, .id (+5 more)

### Community 26 - "Truth/Dare Task Bank"
Cohesion: 0.17
Nodes (10): TaskBank, TDRule, TaskKind, dare, .emoji, .subtitle, .title, truth (+2 more)

### Community 27 - "Progress Recording"
Cohesion: 0.28
Nodes (4): WordStat, .avgSecs, .mastery, .score

### Community 29 - "Placement Test"
Cohesion: 0.30
Nodes (3): PlacementView, .body, Question

### Community 30 - "Siri Shortcuts & Intents"
Cohesion: 0.19
Nodes (8): AppIntents, EnergyActivity, EnergyStatusIntent, PlayDailyWordIntent, WidgetBridge, WordDuelShortcuts, .appShortcuts, Observation

### Community 31 - "Current Word Clues"
Cohesion: 0.18
Nodes (9): Current, .chars, .letterCount, .usesAudio, .usesCloze, .usesDefinition, .usesPicture, .canHint (+1 more)

### Community 32 - "Difficulty Levels"
Cohesion: 0.14
Nodes (12): Difficulty, .botSkill, .color, easy, hard, .hintCost, .id, .label (+4 more)

### Community 33 - "Shared Widget Snapshot"
Cohesion: 0.18
Nodes (4): ActivityKit, ContentState, EnergyActivityAttributes, SharedSnapshot

### Community 34 - "Game Flow Screen"
Cohesion: 0.22
Nodes (9): Combine, GameFlowView, .body, .topBar, ReadyView, ResultView, RoundEndView, Scoreboard (+1 more)

### Community 35 - "Energy Rewards"
Cohesion: 0.22
Nodes (10): EnergyReward, dailyLimit, earned, full, premium, tooShort, FlashcardView, .body (+2 more)

### Community 36 - "Match Setup"
Cohesion: 0.24
Nodes (4): names, SetupView, .body, .single

### Community 37 - "Haptics & Shop"
Cohesion: 0.23
Nodes (6): Haptics, ReportWordButton, .body, ShopView, .body, .powerUps

### Community 38 - "Supabase Keepalive CI"
Cohesion: 0.17
Nodes (11): jobs, ping, name, on, schedule, workflow_dispatch, runs-on, steps (+3 more)

### Community 39 - "iOS Build CI"
Cohesion: 0.18
Nodes (10): runs-on, steps, jobs, build-and-test, name, on, name, run (+2 more)

### Community 40 - "WordBank Loader"
Cohesion: 0.25
Nodes (4): Token, WordBank, .index, .learnedSummary

### Community 42 - "Home Widgets"
Cohesion: 0.27
Nodes (7): Color, EnergyLiveActivity, .body, WordDuelEnergyWidget, WordDuelWidgets, .body, WidgetKit

### Community 43 - "Web Game Turn Engine"
Cohesion: 0.22
Nodes (7): beginTurn(), buildDeck(), DIFF difficulty config (easy/normal/hard), drawTiles(), shuffle(), WORDS word bank (EN word, definition, AZ translation), AZ clue 'bayram' ambiguity (holiday/festival)

### Community 44 - "Turn Results"
Cohesion: 0.22
Nodes (8): .answer, PlayerState, TurnResult, .answer, Why, skipped, solved, time

### Community 46 - "Web Truth/Dare & Legal"
Cohesion: 0.22
Nodes (8): allowedTD() truth/dare choice rules, DARES prompt list, pickTD(), TRUTHS prompt list, WordDuel Privacy Policy (draft), App Store compliance gaps (privacy manifest, policy links, UGC moderation), Public nicknames, report/block and offensive-name rejection, WordDuel Terms of Use (draft)

### Community 47 - "Web Round Flow"
Cohesion: 0.33
Nodes (8): finish(), newRound(), nextRound(), panel(), prepTurn(), renderBoard(), showMatch(), tutu()

### Community 48 - "Backend & Privacy Model"
Cohesion: 0.25
Nodes (8): Anonymous device identifier with hashed secret, Data stored with Supabase in the EU; erase-my-data, Optional username/password account for cross-device progress, Backend risks (Supabase pause, no rate limiting, client-reported scores), Online duel dead-end on unknown word ids, Asynchronous online duel (same 7 words, 24h rooms), Serverless friend challenges (WD1- share codes), Supabase backend 'wordduel' (SECURITY DEFINER API, RLS, keychain device secret)

### Community 49 - "Task Packs"
Cohesion: 0.29
Nodes (6): TaskPack, all, family, friends, .id, .title

### Community 50 - "Web Answer Check & Sound"
Cohesion: 0.29
Nodes (6): beep() WebAudio tone, norm() answer normalisation, sfx sound effects, submitGuess(), tutuMood(), Lenient accent-insensitive matching

### Community 51 - "Energy & Premium Rules"
Cohesion: 0.29
Nodes (5): Client-authoritative energy (clock manipulation), Energy system (max 7, +1/hour, coin refill), Premium subscription (StoreKit 2), Streak freeze, Premium auto-renewing subscription terms

### Community 53 - "Tutu SVG Renderer"
Cohesion: 0.38
Nodes (3): Path, TutuPalette, .body

### Community 54 - "Energy Widget View"
Cohesion: 0.43
Nodes (3): EnergyEntry, EnergyWidgetView, .body

### Community 55 - "Web Game Start"
Cohesion: 0.33
Nodes (5): endRound(), nextTurn(), setupTD(), show(), startGame()

### Community 56 - "Scoring & Architecture"
Cohesion: 0.33
Nodes (5): points() speed-based scoring, S game state object, GameEngine ~480-line class; points formula duplicated in Swift and SQL, Single UserDefaults JSON storage scaling issue, iOS architecture (Models/Store/GameEngine, Data, SwiftUI Views)

### Community 57 - "Söz Duel Vision & Mascot"
Cohesion: 0.33
Nodes (6): Söz Duel web game (index.html), TUTU_SVG inline mascot markup, Game modes (Duel, Party, vs Tutu, Speed, Word of the day), WordDuel vision: game-first 7-language vocabulary app, Tutu parrot mascot SVG, Tutu mood eye states (normal/happy/sad) and wing groups

### Community 59 - "Game Phases"
Cohesion: 0.33
Nodes (6): Phase, matchEnd, playing, ready, result, roundEnd

### Community 61 - "App Icon Art"
Cohesion: 0.50
Nodes (4): SozDuel iOS App Icon (Tutu), Tutu Parrot Mascot, Tutu Mascot Icon (source art), Tutu Parrot Mascot

### Community 63 - "Next Step Hints"
Cohesion: 0.50
Nodes (4): NextStep, daily, practice, review

### Community 64 - "Roadmap Milestones"
Cohesion: 0.67
Nodes (3): No version control, tests, CI or crash reporting, Thin, unverified content (189 words/lang, machine translations), Milestones M1-M5 (content, online, StoreKit, quality, launch)

### Community 65 - "Spaced Repetition (FSRS)"
Cohesion: 0.67
Nodes (3): Headless randomised engine test (1487 games, 7112 assertions), Adaptive practice word weighting, FSRS spaced-repetition scheduler

## Ambiguous Edges - Review These
- `points() speed-based scoring` → `GameEngine ~480-line class; points formula duplicated in Swift and SQL`  [AMBIGUOUS]
  index.html · relation: semantically_similar_to
- `Supabase backend 'wordduel' (SECURITY DEFINER API, RLS, keychain device secret)` → `Optional username/password account for cross-device progress`  [AMBIGUOUS]
  ios/docs/privacy.html · relation: conceptually_related_to

## Knowledge Gaps
- **295 isolated node(s):** `.rankKey`, `.points`, `.usesDefinition`, `.usesPicture`, `.usesCloze` (+290 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 418 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **15 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStore` connect `AppStore State & Streaks` to `Difficulty Levels`, `Shared Widget Snapshot`, `Online Leaderboard & Duels`, `Game Flow Screen`, `Background Tasks & Services`, `Core Codable Models`, `Account API`, `Friend Challenge Codes`, `GameEngine Core`, `Localization & Config`, `Answer Matching`, `Store Mutations`, `Languages`, `Turn Flow & Speed Mode`, `Word Mastery`, `Progress Recording`, `Energy Economy`?**
  _High betweenness centrality (0.203) - this node is a cross-community bridge._
- **Are the 4 inferred relationships involving `AppStore` (e.g. with `SozDuelApp` and `.body`) actually correct?**
  _`AppStore` has 4 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.rankKey`, `.points`, `.usesDefinition` to the rest of the system?**
  _295 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Online Leaderboard & Duels` be split into smaller, more focused modules?**
  _Cohesion score 0.0582731889869019 - nodes in this community are weakly interconnected._
- **Why does `Lang` connect `Languages` to `Online Leaderboard & Duels`, `AppStore State & Streaks`, `Core Codable Models`, `Auth Form Views`, `Account API`, `Friend Challenge Codes`, `GameEngine Core`, `Localization & Config`, `Pronunciation Coach`, `UI Components & Energy`, `Account & Course Views`, `Store Mutations`, `Animations & Effects`, `Turn Flow & Speed Mode`, `Learn Tab & Dictionary`, `Truth/Dare Task Bank`, `Progress Recording`, `Placement Test`, `Current Word Clues`, `Haptics & Shop`, `WordBank Loader`, `Answer Matching`, `Turn Results`, `Task Packs`, `Cloze Sentences`?**
  _High betweenness centrality (0.117) - this node is a cross-community bridge._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `points() speed-based scoring` and `GameEngine ~480-line class; points formula duplicated in Swift and SQL`?**
  _Edge tagged AMBIGUOUS (relation: semantically_similar_to) - confidence is low._
- **What is the exact relationship between `Supabase backend 'wordduel' (SECURITY DEFINER API, RLS, keychain device secret)` and `Optional username/password account for cross-device progress`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._