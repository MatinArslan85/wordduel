# Accounts, login methods and profile picture

## What works without any extra setup
* **Username + password**, optional **e-mail** at sign-up (log in with either).
* Profile picture: photo from the library (cropped to 256 px, ~20 KB) or an emoji avatar; synced to the account.
* Several learning languages (profiles) per account; progress synced to the server (`backend/migrations/003`, `004`).

## Sign in with Apple (needs a paid Apple Developer Program account)
1. developer.apple.com ▸ Certificates, Identifiers & Profiles ▸ Identifiers ▸ your App ID ▸ enable **Sign In with Apple**.
2. The Release build already carries the entitlement (`ios/Config/SozDuel.Release.entitlements`). Debug builds for a free
   Personal Team do **not** (free teams cannot use this capability); the button shows a friendly message there.
3. In `ios/SozDuel/Services/Online.swift` set `appleSignInEnabled = true` before shipping.
4. Supabase ▸ Edge Functions ▸ Secrets: `APPLE_BUNDLE_IDS` = your final bundle id (default already lists the two development ids).

## Sign in with Google
1. console.cloud.google.com ▸ APIs & Services ▸ OAuth consent screen (External, add the app name and your e-mail).
2. Credentials ▸ Create credentials ▸ **OAuth client ID** ▸ type **iOS** ▸ bundle id = the app's bundle id. Copy the client ID
   (`1234-abc.apps.googleusercontent.com`).
3. Put it in `OnlineConfig.googleClientID` (`Online.swift`) **and** in the Supabase secret `GOOGLE_CLIENT_IDS`
   (Edge Functions ▸ Secrets; several ids are comma separated).
4. Until both are set, the Google button is hidden in release builds and shows "not set up yet" in debug builds.

## How the server verifies Apple / Google
`backend/functions/wd-oauth/index.ts` downloads Apple's / Google's public keys, checks signature, issuer, audience (bundle id /
client id), expiry and the one-time nonce, and only then calls `wd_acc_oauth` (executable by the service role only) to find or
create the account and issue a session token.

## Known limits
* No password reset (no e-mail is sent). Accounts created with Apple/Google have no password.
* E-mail is not verified; it is only an alternative login name.
* Signing in with Apple/Google on a second phone works through the same identity, but an existing username account cannot be
  linked to an Apple/Google identity yet.
