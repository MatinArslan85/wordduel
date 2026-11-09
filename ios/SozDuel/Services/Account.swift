import Foundation

/// Username + password accounts stored on the WordDuel backend (see backend/migrations/003_accounts.sql).
/// The password is only sent over HTTPS when signing up, logging in or deleting the account; the device keeps a random session token in the Keychain.
enum AccountAPI {
    struct Session { let token: String; let username: String }
    struct Pulled {
        var username: String
        var meta: MetaBlob?
        var courses: [(target: String, blob: CourseBlob)]
    }

    private static func session(_ data: Data) throws -> Session {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw OnlineError(message: "decode") }
        if let e = o["error"] as? String { throw OnlineError(message: e) }
        guard let t = o["token"] as? String, let u = o["username"] as? String else { throw OnlineError(message: "decode") }
        return Session(token: t, username: u)
    }

    static func signup(username: String, password: String) async throws -> Session {
        try session(try await Online.call("wd_acc_signup", ["p_username": username, "p_password": password]))
    }
    static func login(username: String, password: String) async throws -> Session {
        try session(try await Online.call("wd_acc_login", ["p_username": username, "p_password": password]))
    }
    static func logout(token: String) async { _ = try? await Online.call("wd_acc_logout", ["p_token": token]) }

    static func delete(token: String, password: String) async throws {
        let d = try await Online.call("wd_acc_delete", ["p_token": token, "p_password": password])
        if let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let e = o["error"] as? String { throw OnlineError(message: e) }
    }

    static func push(token: String, meta: MetaBlob, courses: [String: CourseBlob]) async throws {
        let enc = JSONEncoder()
        let metaObj = try JSONSerialization.jsonObject(with: try enc.encode(meta))
        var cs: [String: Any] = [:]
        for (k, v) in courses { cs[k] = try JSONSerialization.jsonObject(with: try enc.encode(v)) }
        _ = try await Online.call("wd_acc_push", ["p_token": token, "p_meta": metaObj, "p_courses": cs])
    }

    static func pull(token: String) async throws -> Pulled {
        let d = try await Online.call("wd_acc_pull", ["p_token": token])
        guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { throw OnlineError(message: "decode") }
        let dec = JSONDecoder()
        var meta: MetaBlob?
        if let m = o["meta"], !(m is NSNull), let md = try? JSONSerialization.data(withJSONObject: m) { meta = try? dec.decode(MetaBlob.self, from: md) }
        var courses: [(String, CourseBlob)] = []
        for c in (o["courses"] as? [[String: Any]]) ?? [] {
            guard let t = c["target"] as? String, let raw = c["data"], let rd = try? JSONSerialization.data(withJSONObject: raw), let b = try? dec.decode(CourseBlob.self, from: rd) else { continue }
            courses.append((t, b))
        }
        return Pulled(username: (o["username"] as? String) ?? "", meta: meta, courses: courses)
    }
}

/// One language's learning data (word ids without the language prefix).
struct CourseBlob: Codable {
    var progress: [String: WordProgress] = [:]
    var stats: [String: WordStat] = [:]
    var found: [String] = []
}

/// Account-level progress that follows the player to another phone.
struct MetaBlob: Codable {
    var modified = Date(timeIntervalSince1970: 0)
    var xp = 0, coins = 0, freezes = 0
    var daily = DailyState()
    var achievements: [String] = []
    var owned: [String] = []
    var color = "", hat = "", face = ""
    var native = "", target = "", dailyGoal = 5
    var courses: [String] = []
    var placement = ""
}

extension AppStore {
    static let tokenKey = "acc_token"
    var accountToken: String? { Keychain.get(Self.tokenKey) }
    var isSignedIn: Bool { !data.account.isEmpty && accountToken != nil }

    // MARK: Building and merging blobs

    private func courseBlob(_ l: Lang) -> CourseBlob {
        let pre = l.rawValue + "."
        var b = CourseBlob()
        for (k, v) in data.progress where k.hasPrefix(pre) { b.progress[String(k.dropFirst(pre.count))] = v }
        for (k, v) in data.wordStats where k.hasPrefix(pre) { b.stats[String(k.dropFirst(pre.count))] = v }
        b.found = data.found.filter { $0.hasPrefix(pre) }.map { String($0.dropFirst(pre.count)) }
        return b
    }

    private func metaBlob() -> MetaBlob {
        MetaBlob(modified: data.metaModified, xp: data.xp, coins: data.coins, freezes: data.freezes, daily: data.daily,
                 achievements: Array(data.achievements), owned: Array(data.owned), color: data.color, hat: data.hat, face: data.face,
                 native: data.settings.native.rawValue, target: data.settings.target.rawValue, dailyGoal: data.settings.dailyGoal,
                 courses: learningCourses.map(\.rawValue), placement: data.settings.placement)
    }

    /// Merges what the server has into this device. Words: the side with more attempts wins; found sets are united;
    /// account meta: the newer side (or the side with more XP) wins.
    private func merge(_ pulled: AccountAPI.Pulled) {
        let signedInFresh = !data.settings.onboarded
        update { p in
            for (t, blob) in pulled.courses {
                guard Lang(rawValue: t) != nil else { continue }
                let pre = t + "."
                for (id, rs) in blob.stats {
                    let k = pre + id
                    if let ls = p.wordStats[k], ls.attempts >= rs.attempts { continue }
                    p.wordStats[k] = rs
                    if let pr = blob.progress[id] { p.progress[k] = pr }
                }
                for (id, rp) in blob.progress where blob.stats[id] == nil {
                    let k = pre + id
                    if let lp = p.progress[k], (lp.last ?? .distantPast) >= (rp.last ?? .distantPast) { continue }
                    p.progress[k] = rp
                }
                for id in blob.found { p.found.insert(pre + id) }
                if !p.courses.contains(t) { p.courses.append(t) }
            }
            if let m = pulled.meta {
                for c in m.courses where Lang(rawValue: c) != nil && !p.courses.contains(c) { p.courses.append(c) }
                if signedInFresh { p.courses = m.courses.filter { Lang(rawValue: $0) != nil } + p.courses.filter { !m.courses.contains($0) } }   // keep the account's own order
                if m.modified > p.metaModified || m.xp > p.xp {
                    p.xp = m.xp
                    p.coins = m.coins; p.freezes = m.freezes; p.daily = m.daily
                    p.achievements.formUnion(m.achievements); p.owned.formUnion(m.owned)
                    if !m.color.isEmpty { p.color = m.color; p.hat = m.hat; p.face = m.face }
                    p.settings.dailyGoal = m.dailyGoal
                    if !m.placement.isEmpty { p.settings.placement = m.placement }
                    if signedInFresh, let n = Lang(rawValue: m.native) { p.settings.native = n }
                    if signedInFresh, let t = Lang(rawValue: m.target), t != p.settings.native { p.settings.target = t }
                }
                if signedInFresh && !pulled.courses.isEmpty { p.settings.onboarded = true; p.settings.tutorialSeen = true }
            }
        }
    }

    // MARK: Sync

    /// Debounced push of the changed languages and the account meta (runs ~20 s after the last change).
    func scheduleSync() {
        syncTask?.cancel()
        syncTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.syncPush()
        }
    }

    @MainActor func syncPush(all: Bool = false) async {
        guard let token = accountToken, !data.account.isEmpty, OnlineConfig.isConfigured else { return }
        syncing = true; defer { syncing = false }
        let targets = all ? Set(learningCourses.map(\.rawValue)) : dirtyCourses
        var blobs: [String: CourseBlob] = [:]
        for t in targets { if let l = Lang(rawValue: t) { blobs[t] = courseBlob(l) } }
        do {
            try await AccountAPI.push(token: token, meta: metaBlob(), courses: blobs)
            dirtyCourses.subtract(targets); lastSynced = Date(); syncError = nil
        } catch let e as OnlineError { handleSyncError(e) } catch { syncError = L("auth.err.offline") }
    }

    @MainActor func syncPull() async {
        guard let token = accountToken, !data.account.isEmpty, OnlineConfig.isConfigured else { return }
        syncing = true; defer { syncing = false }
        do {
            merge(try await AccountAPI.pull(token: token))
            lastSynced = Date(); syncError = nil
        } catch let e as OnlineError { handleSyncError(e) } catch { syncError = L("auth.err.offline") }
    }

    /// Full two-way sync (used after sign-in and by the "Sync now" button).
    @MainActor func syncNow() async {
        await syncPull()
        guard syncError == nil else { return }
        await syncPush(all: true)
    }

    private func handleSyncError(_ e: OnlineError) {
        if e.message == "unauthorized" {     // the session expired or was revoked
            Keychain.remove(Self.tokenKey)
            update { $0.account = "" }
        }
        syncError = e.friendly
    }

    @MainActor func finishSignIn(_ s: AccountAPI.Session) async {
        Keychain.set(Self.tokenKey, s.token)
        update { $0.account = s.username }
        await syncNow()
    }

    @MainActor func signOut() async {
        if let t = accountToken { await AccountAPI.logout(token: t) }
        Keychain.remove(Self.tokenKey)
        syncTask?.cancel()
        update { $0.account = "" }
        lastSynced = nil; syncError = nil; dirtyCourses = []
    }

    @MainActor func deleteAccount(password: String) async throws {
        guard let t = accountToken else { return }
        try await AccountAPI.delete(token: t, password: password)
        Keychain.remove(Self.tokenKey)
        syncTask?.cancel()
        update { $0.account = "" }
        lastSynced = nil; syncError = nil; dirtyCourses = []
    }
}
