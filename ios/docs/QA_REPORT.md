# WordDuel — QA report (2.1 + online backend)

Scope: clean Release build, static checks, data audit, headless engine/store test (1 487 randomised games, 7 112 assertions),
simulator runs (small phone with maximum text + dark mode, iPad), live-backend tests. Findings are ranked by release risk.

## What I could NOT test
VoiceOver, a real device (suspend/resume, performance, haptics), the widget and Live Activity (only build + embed verified),
StoreKit purchases, speech recognition, a live two-phone online duel, any real user. Treat these as unverified, not as passing.

## 🔴 High — fix before release
1. **Maximum Dynamic Type breaks the game screen.** At Accessibility XXXL (iPhone 17e) the pinned header + scoreboard fill the whole screen:
   the clue, letter tiles and answer field are unreachable, chips truncate ("P…"), the Check button shows "…". The game is unplayable for users who rely on large text.
2. **Online duel dead-ends.** A duel deck containing word ids the player's app does not know (older/newer version) gives an empty deck: the player cannot start.
   A partially unknown deck silently gives one player fewer words, so the score comparison is unfair. No app-version check exists.
3. **App Store compliance gaps.** No `PrivacyInfo.xcprivacy` (UserDefaults/required-reason APIs). Paywall has no Terms of Use / Privacy Policy links and no policy URL exists.
   User-generated nicknames on a public leaderboard without filtering, report or block (Guideline 1.2). Subscription products do not exist in App Store Connect.
4. **Content is thin and unverified.** 189 words per language (a daily user sees repeats after ~6 months; fast learners finish the bank in weeks).
   All translations and 1 134 sentences were machine-written without native review. Spanish is Latin-American (computadora, boleto, billetera, maestro) with no regional option.
   French has no word for "silver", Azerbaijani "destination" (17 letters) and German "nurse"/"unemployment" (16) are unplayable, French "coeur" lacks the ligature.
5. **No safety net for the project.** The folder is not under version control. No automated tests, no CI, no crash reporting, no analytics.
6. **Backend risks.** Supabase free projects pause after about a week without activity (online features would silently fail). No rate limiting: anyone with the public key can
   register unlimited players and post plausible forged results; scores are client-reported. Nicknames can impersonate others. The Finovo project was paused to free a slot.
7. **Energy is client-authoritative.** Moving the device clock forward grants free energy (moving it back is handled). Leaving a game or a crash after the round started
   loses the energy point. The countdown is a 1-second `Timer` rather than a deadline: on a device the clock can stop while the app is suspended (the simulator does not suspend, so not reproduced).

## 🟠 Medium
- **Category purity.** Choosing a category still mixes in other categories when it is small: "Body" (8 words) and "People" (10) never give a pure 14-card deck (up to 42% off-category);
  in the randomised run 43% of category games contained off-category words (party mode, many words). The player is never told.
- **Storage.** Everything lives in one UserDefaults JSON: about 407 KB for a user who played all 7 languages; each `update()` re-encodes it (~6 ms on a Mac) and asks WidgetKit to reload
  (reload budget). It will not scale; move to files/SwiftData.
- **iPad.** Works, but content is stretched across the full width with tiny tiles and large empty space; no adaptive layout or max width.
- **No how-to-play.** First-time users get language selection and a placement test, but no explanation of tiles, hints, scoring or energy.
- **Online duel is asynchronous only**, with no push notification when the opponent finishes (the app polls for about 2 minutes).
- **After returning from the background the answer field loses focus** (keyboard disappears).
- **Azerbaijani**: speech output falls back to a Turkish voice; pronunciation check is hidden (Apple has no AZ recogniser).
- **Lenient matching** ignores accents, so e.g. "ano" is accepted for "año" (4 Spanish words contain ñ).
- **Ambiguity**: Azerbaijani clue "bayram" belongs to both "holiday" and "festival".
- **Placement test** is coarse: 2 questions per level, only 9 C1 words, 44 A1 words.
- **Localisation gaps**: permission texts, widget and Shortcuts phrases are English only; the app has its own language system, not String Catalogs (no translator tooling).
- `recordDaily` is not idempotent on its own (a second call on the same day raises the streak); the UI prevents it today.

## 🟢 Low
- 3 compiler warnings (Sendable capture in Speaking, deprecated `scanDouble`); 8 unused string keys (`onb.start`, `learn.learned`, `learn.empty`, `learn.box`, …).
- Debug launch flags exist in the source (compiled out of Release; verified none in the binary).
- `GameEngine` mixes all modes in one ~480-line class; points formula is duplicated in Swift and SQL.

## ✅ Verified OK
- Clean Release build succeeds; app 10 MB; no debug symbols leaked.
- 1 487 randomised games (all modes, 42 language pairs, difficulties, categories, clue styles, 1–6 players): no crash, no real stall, decks without duplicates, correct energy accounting.
- Energy: regeneration, spend, cap, empty gate, clock-set-back, refill, earn-by-review limits, premium. Streak: continue, freeze, premium protection, reset, loss.
- FSRS: scheduled interval gives exactly 90% recall; lapses return due immediately; interval cap 365 days.
- Daily word is identical for every native language and varies for 189 consecutive days.
- Answer matching (case, accents, hyphens, alternatives), cloze generation (1 293 of 1 323 sentences).
- Backend: hijack attempt, duplicate/forged/out-of-range submissions, third-player join, direct table access: all rejected. Swift client round-trips against the real server.
- No force-unwraps or `try!` in app code; no untranslated UI strings except the brand "Premium".
