import Foundation

/// Legal texts shown inside the app (and mirrored in docs/privacy.html and docs/terms.html for the App Store listing).
/// Set `baseURL` to the public address of those pages once they are hosted; the paywall then also offers web links.
enum Legal {
    static let baseURL: String? = nil                       // e.g. "https://example.com/wordduel"
    static var privacyURL: URL? { baseURL.flatMap { URL(string: $0 + "/privacy.html") } }
    static var termsURL: URL? { baseURL.flatMap { URL(string: $0 + "/terms.html") } }

    static let privacy = """
    Privacy Policy

    WordDuel is a vocabulary game. It works without an account and without e-mail.

    What stays on your device
    Your progress, statistics, settings, learned words and purchases state are stored on your device only.

    What is sent to our server, and only if you use online features
    • A random anonymous identifier created on your device (the matching secret is kept in your Keychain; the server stores only a hash).
    • The nickname you choose, shown to other players as "Nickname#1234".
    • Only if you create an account: your username, your password (stored only as a salted hash, never in plain text), an optional e-mail address (used only to let you log in) and your learning progress (words, languages learned, coins, streak) so you can continue on another phone. If you sign in with Apple or Google we receive only a stable identifier and, if you allow it, your e-mail address. An optional profile picture (256 px) is stored with your account and shown only to you. You can delete the account and its data at any time in Profile ▸ Account ▸ Delete account.
    • Your daily-word results (language, day, time, hints, success) and online-duel scores.
    • Reports you send about other players or about a translation.
    Optional: anonymous crash diagnostics, only if you switch "Send anonymous crash reports" on.

    What we do not do
    We do not track you across apps or websites, show ads, sell data, or ask for your name, e-mail, contacts or location.

    Where and how long
    Data is stored with our hosting provider Supabase in the EU. Duel rooms are deleted after 24 hours. You can erase your online profile and results at any time in Profile ▸ Friends ▸ Global ▸ "Leave and erase my data".

    Purchases
    Subscriptions are processed by Apple. We never see your payment details.

    Children
    The app is not directed at children under 13 and does not knowingly collect their data.

    Contact
    Use the e-mail address shown on the App Store page.
    """

    static let terms = """
    Terms of Use

    By using WordDuel you agree to these terms.

    Use
    WordDuel is provided for personal, non-commercial language learning and play. Do not cheat the leaderboards, attack the service, or send abusive nicknames or reports.

    Nicknames and community
    Nicknames are public. Offensive nicknames are rejected, and players can report or block others. Accounts can be hidden or removed for abuse.

    Subscriptions
    WordDuel Premium (unlimited energy and automatic streak protection) is an auto-renewing subscription, monthly or yearly. Payment is charged to your Apple ID at confirmation of purchase. The subscription renews automatically unless cancelled at least 24 hours before the end of the current period. Manage or cancel it in your Apple ID settings. Prices are shown before you subscribe.

    Content
    Translations are provided for learning and may contain mistakes; please report them with the flag button. Truth/Dare prompts are for fun among consenting players.

    No warranty
    The app is provided "as is". To the extent permitted by law we are not liable for indirect damages.

    Changes
    We may update these terms; continued use means you accept the changes.
    """
}
