# WordDuel — Product Roadmap & Project Notes

## Vision
A global, game-first language-learning app: learn vocabulary by playing duels, party rounds, speed runs and a daily word.
Any of 7 languages can be the learner's native language (UI + clues) or the target language.

## Current release (2.0)
| Area | Status |
|---|---|
| Languages | EN, AZ, TR, RU, ES, DE, FR (data-driven: `Data/WordBank.swift`, `Data/Strings.swift`) |
| Modes | Duel (2), Party (3–6), vs Tutu, Speed (60 s), Word of the day |
| Energy | Max 7 ⚡. A round costs 1 ⚡ (every mode except the daily word). +1 ⚡ per hour, computed from timestamps so it also regenerates while the app is closed. Coin refill (25 🪙). Local notification when full. |
| Learning | Spaced repetition (1/3/7/14/30 days), flashcards, dictionary, pronunciation (AVSpeechSynthesizer), CEFR level, example sentences (EN) |
| Retention | Daily streak, daily goal, XP/levels, 17 achievements, coins + Tutu shop |
| Quality | Tolerant persistence (schema migration), accessibility labels, dark mode, Dynamic Type friendly |

## Architecture
- `Models/` — `Models.swift` (languages, words, modes), `Store.swift` (persistence, energy, SRS, XP), `GameEngine.swift` (all game rules), `L10n.swift`
- `Data/` — generated word bank, localized strings, truth/dare bank
- `Views/` — SwiftUI only. Tabs: Play / Learn / Progress / Profile
- Rule: **view init and engine init must be side-effect free** (energy is charged in `PlayTab.launch` and `GameEngine.nextRound`).

## Known gaps / next milestones
1. **M1 – Content**: 189 words → 1000+ per language; verified CEFR levels; native-speaker review of the AZ/TR/RU/ES/DE/FR forms; example sentences for non-English targets.
2. **M2 – Online**: Supabase backend (auth, realtime duel rooms, leaderboards). Needs a project + schema.
3. **M3 – Game Center / StoreKit**: leaderboards, achievements sync, energy packs / subscription ("unlimited energy").
4. **M4 – Quality**: XCTest target (energy math, folding, engine turn flow), UI tests, CI (GitHub Actions + `xcodebuild test`).
5. **M5 – Launch**: App Store listing per language, privacy policy, screenshots, ASO keywords, TestFlight beta.
6. More languages (IT, PT, AR, JA…) — add a `Lang` case, a column in the word table, and a column in `Strings.raw`.

## Decisions log
- Daily word is free of energy (retention hook); easy to change via `GameMode.costsEnergy`.
- Clues are translations in the learner's native language; English-target players can opt into English definitions.
- Answer matching ignores case, accents and spaces (`fold()`), so keyboards without special letters still work.

## Adaptive practice (shipped)
Single-player modes (vs Tutu, Speed) pick words by weight: hard ×3, effort ×1.8, unseen ×1, known ×0.35, and ×1.5 if an SRS review is due.
Measured in a simulation (30 words, 14-word rounds): a hard word appears in 78% of rounds, effort 60%, new 40%, known 16%. Toggle in the setup sheet.
Not applied to Duel/Party on purpose: the learning history belongs to one person.

## Shipped in 2.1 (all nine research ideas)
| # | Feature | Notes |
|---|---|---|
| 1 | Earn energy by learning | Finishing a review session (3+ cards) gives +1 ⚡, max 2 per day. Premium ignores the cap. |
| 2 | Streak freeze | 50 🪙 each, max 2. A single missed day is forgiven automatically; Premium has unlimited protection. |
| 3 | FSRS scheduler | `Models/FSRS.swift`. Rating from play: miss = Again, supported = Hard, effort = Good, fast = Easy. Intervals capped at 365 days. Old fixed-box data is migrated. |
| 4 | Friend challenges | Serverless: share text carries a `WD1-…` code; paste friends' codes to build today's and weekly boards. Real-time global leaderboards need a backend (not built). |
| 5 | Listening + speaking | "Listening" round type; "Say it" pronunciation check (Speech framework) in results and flashcards. Apple has no Azerbaijani recognizer, so the mic button is hidden for AZ. |
| 6 | Sentence context | `Data/Sentences.swift`: a sentence for every word in all 7 languages, shown on results/flashcards. "Sentence" (cloze) round type blanks the answer when it appears as a whole word (1293 of 1323 sentences qualify). |
| 7 | Placement test | 10 questions A1–C1; sets starting difficulty; in onboarding and Profile. |
| 8 | Widget / Live Activity / Shortcuts | `SozDuelWidgets` extension (home + lock-screen widgets, energy-refill Live Activity), App Group `group.com.matinarslan.sozduel`; App Intents for "Play the word of the day" and "Check my energy". |
| 9 | Premium | StoreKit 2 (`Services/Premium.swift`), test products in `Products.storekit` (selected by the shared scheme). Unlimited energy + automatic streak protection. |

### Before the App Store
- Create the two subscription products in App Store Connect with ids `com.matinarslan.sozduel.premium.monthly` / `.yearly`.
- Select your Team for both targets (the App Group and Live Activities need a real signing identity on device).
- Re-verify the generated translations and the 1134 new sentences with native speakers.
- Backend is live (see below). Set up a staging project before real users, and add rate limiting / abuse monitoring.

## Online backend (shipped)
- Supabase project `wordduel` (eu-central-1, ref `bvfjhlgxxjolsobtomdm`), schema in `backend/migrations/001_wordduel.sql`.
- No Supabase Auth and no personal data: each device holds a random id + secret in the Keychain, the server stores only `sha256(secret)`.
- Tables are closed to the API (RLS on, no policies); the app calls validated `SECURITY DEFINER` functions: register, submit daily (first result per day stands), daily/weekly boards, create/join duel, submit duel score (once per side), delete me.
- Online duels are asynchronous: both players play the same 7 words on their own phones; scores compare when both are done. Rooms expire after 24 h.
- Verified: hijack attempts, duplicate/forged submissions, bad input, third-player joins and direct table access are all rejected (HTTP tests + Swift client run against the real server). Advisor warnings about anon-executable SECURITY DEFINER functions are intentional (they are the public API).
- Known limits: scores are client-reported, so a determined cheater can post plausible values (bounds are enforced, not proof of play); names are not profanity-filtered.
