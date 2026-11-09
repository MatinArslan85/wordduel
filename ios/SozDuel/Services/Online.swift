import Foundation
import Security

/// Filled in with the Supabase project URL and publishable (anon) key once the backend exists.
/// The anon key is designed to be public: every table is closed and the app only calls validated functions.
enum OnlineConfig {
    static let url = "https://bvfjhlgxxjolsobtomdm.supabase.co"
    static let anonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJ2ZmpobGd4eGpvbHNvYnRvbWRtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTQyMjM2MzQsImV4cCI6MjEwOTc5OTYzNH0.p-urDNNSqI8qJB931eEAKkETr0Hp_O-N13D5lTR0rSM"
    static var isConfigured: Bool { !url.isEmpty && !anonKey.isEmpty }
    /// OAuth client ID of the iOS app from Google Cloud Console (APIs & Services ▸ Credentials ▸ OAuth client ID ▸ iOS).
    /// Leave empty until it exists: the Google button is then hidden in release builds. Add the same ID to the `GOOGLE_CLIENT_IDS` Edge Function secret.
    static let googleClientID = ""
    /// Show "Sign in with Apple" in release builds. Turn on after the paid Developer account has the capability (see docs/ACCOUNTS.md).
    static let appleSignInEnabled = false
}

struct OnlineError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
    /// Friendly, localised text for the known server errors.
    var friendly: String {
        switch message {
        case "not_found": return L("online.err.notFound")
        case "full": return L("online.err.full")
        case "too_many_duels": return L("online.err.tooMany")
        case "unavailable": return L("online.err.unavailable")
        case "bad_name": return L("online.err.badName")
        case "update_required": return L("online.err.update")
        case "rate_limited": return L("online.err.rate")
        case "bad_score": return L("online.err.badScore")
        case "bad_credentials": return L("auth.err.credentials")
        case "bad_username": return L("auth.err.username")
        case "bad_password": return L("auth.err.password")
        case "username_taken": return L("auth.err.taken")
        case "unauthorized": return L("auth.err.session")
        case "bad_email": return L("auth.err.email")
        case "email_taken": return L("auth.err.emailTaken")
        case "provider_not_configured": return L("auth.err.notConfigured")
        case "invalid_token": return L("auth.err.invalidToken")
        case "bad_image": return L("avatar.err")
        default: return L("online.err.generic")
        }
    }
}

enum Keychain {
    static func get(_ key: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "wordduel.online",
                                kSecAttrAccount as String: key, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func set(_ key: String, _ value: String) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "wordduel.online", kSecAttrAccount as String: key]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }
    static func remove(_ key: String) {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "wordduel.online", kSecAttrAccount as String: key] as CFDictionary)
    }
}

/// Anonymous identity of this device: a random id and secret (the server only keeps a hash of the secret).
struct OnlineIdentity {
    let id: UUID
    let secret: String
    static func load() -> OnlineIdentity {
        if let i = Keychain.get("player_id"), let id = UUID(uuidString: i), let s = Keychain.get("player_secret") { return OnlineIdentity(id: id, secret: s) }
        let id = UUID()
        let secret = (0..<4).map { _ in UUID().uuidString.replacingOccurrences(of: "-", with: "") }.joined()
        Keychain.set("player_id", id.uuidString); Keychain.set("player_secret", secret)
        return OnlineIdentity(id: id, secret: secret)
    }
    static func erase() { Keychain.remove("player_id"); Keychain.remove("player_secret") }
}

struct BoardRow: Decodable, Identifiable {
    let rank: Int
    let name: String
    let win: Bool
    let secs: Int
    let hints: Int
    let points: Int
    let is_me: Bool?
    let pid: String?
    var id: String { "\(rank)-\(name)-\(secs)-\(hints)" }
}

struct WeeklyRow: Decodable, Identifiable {
    let rank: Int
    let name: String
    let total: Int
    let days: Int
    let is_me: Bool?
    let pid: String?
    var id: String { "\(rank)-\(name)" }
}

struct DuelInfo: Decodable {
    let code: String
    let lang: String
    let deck: [String]
    let host_name: String?
}

struct DuelState: Decodable, Identifiable {
    let code: String
    let lang: String
    let host_name: String?
    let guest_name: String?
    let host_score: Int?
    let guest_score: Int?
    let host_found: Int?
    let guest_found: Int?
    let cards: Int
    let me: String?
    var id: String { code }

    var iAmHost: Bool { me == "host" }
    var myScore: Int? { iAmHost ? host_score : guest_score }
    var oppScore: Int? { iAmHost ? guest_score : host_score }
    var oppName: String? { iAmHost ? guest_name : host_name }
    var oppJoined: Bool { oppName != nil }
    var finished: Bool { myScore != nil && oppScore != nil }
    /// 1 = I win, 0 = draw, -1 = I lose, nil = not decided yet.
    var outcome: Int? {
        guard let m = myScore, let o = oppScore else { return nil }
        return m == o ? 0 : (m > o ? 1 : -1)
    }
}

/// Thin PostgREST client. Every call goes through a SECURITY DEFINER function (see backend/migrations).
enum Online {
    private static var registeredAs: String?

    static func call(_ fn: String, _ body: [String: Any]) async throws -> Data {
        guard OnlineConfig.isConfigured, let url = URL(string: OnlineConfig.url + "/rest/v1/rpc/" + fn) else { throw OnlineError(message: "unavailable") }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.setValue(OnlineConfig.anonKey, forHTTPHeaderField: "apikey")
        if OnlineConfig.anonKey.hasPrefix("eyJ") { req.setValue("Bearer " + OnlineConfig.anonKey, forHTTPHeaderField: "Authorization") }   // publishable keys are not JWTs
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw OnlineError(message: "unavailable") }
        guard (200..<300).contains(http.statusCode) else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["message"] as? String
            throw OnlineError(message: msg ?? "http_\(http.statusCode)")
        }
        return data
    }

    private static func decode<T: Decodable>(_ data: Data, _ type: T.Type) throws -> T {
        do { return try JSONDecoder().decode(T.self, from: data) } catch { throw OnlineError(message: "decode") }
    }

    private static func auth(_ extra: [String: Any]) -> [String: Any] {
        let me = OnlineIdentity.load()
        var b: [String: Any] = ["p_id": me.id.uuidString, "p_secret": me.secret]
        extra.forEach { b[$0.key] = $0.value }
        return b
    }

    /// Creates or updates the anonymous profile (idempotent).
    static func register(name: String) async throws {
        if registeredAs == name { return }
        _ = try await call("wd_register", auth(["p_name": name]))
        registeredAs = name
    }

    static func submitDaily(_ r: ChallengeResult, name: String) async throws {
        try await register(name: name)
        _ = try await call("wd_submit_daily", auth(["p_day": r.day, "p_lang": r.lang, "p_win": r.win, "p_secs": max(1, min(300, r.secs)), "p_hints": min(30, r.hints)]))
    }

    static func dailyBoard(day: Int, lang: Lang) async throws -> [BoardRow] {
        let me = OnlineIdentity.load().id.uuidString
        return try decode(try await call("wd_daily_board", ["p_day": day, "p_lang": lang.rawValue, "p_me": me, "p_limit": 50]), [BoardRow].self)
    }

    static func weeklyBoard(day: Int, lang: Lang) async throws -> [WeeklyRow] {
        let me = OnlineIdentity.load().id.uuidString
        return try decode(try await call("wd_weekly_board", ["p_day": day, "p_lang": lang.rawValue, "p_me": me, "p_limit": 50]), [WeeklyRow].self)
    }

    static func createDuel(lang: Lang, deck: [String], name: String) async throws -> String {
        try await register(name: name)
        let data = try await call("wd_create_duel", auth(["p_lang": lang.rawValue, "p_deck": deck, "p_bank": WordBank.version]))
        return try decode(data, String.self)
    }

    static func joinDuel(code: String, name: String) async throws -> DuelInfo {
        try await register(name: name)
        return try decode(try await call("wd_join_duel", auth(["p_code": code, "p_bank": WordBank.version])), DuelInfo.self)
    }

    static func duelState(code: String) async throws -> DuelState {
        let me = OnlineIdentity.load().id.uuidString
        return try decode(try await call("wd_duel_state", ["p_code": code, "p_me": me]), DuelState.self)
    }

    static func submitDuel(code: String, score: Int, found: Int) async throws -> DuelState {
        try decode(try await call("wd_submit_duel", auth(["p_code": code, "p_score": score, "p_found": found])), DuelState.self)
    }

    /// Anchors the trusted clock to server time (undoes device-clock changes made while the app was closed).
    static func syncTime() async {
        guard let data = try? await call("wd_now", [:]), let text = try? decode(data, String.self), let d = TrustedClock.parse(text) else { return }
        TrustedClock.adopt(server: d)
    }

    static func report(player pid: String, reason: String) async throws {
        _ = try await call("wd_report", auth(["p_target": pid, "p_reason": reason]))
    }

    /// Anonymous "this translation looks wrong" note for the content team.
    static func reportWord(id: String, lang: Lang, note: String) async throws {
        _ = try await call("wd_report_word", ["p_word": id, "p_lang": lang.rawValue, "p_note": note])
    }

    static func sendCrash(_ body: String) async {
        _ = try? await call("wd_crash", ["p_body": body])
    }

    /// Erases everything the server holds about this device and forgets the identity.
    static func deleteMe() async throws {
        _ = try await call("wd_delete_me", auth([:]))
        OnlineIdentity.erase()
        registeredAs = nil
    }
}
