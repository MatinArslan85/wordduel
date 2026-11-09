import Foundation
import AuthenticationServices
import CryptoKit
import UIKit

/// "Continue with Apple / Google": the app only obtains an identity token; the server (`wd-oauth` Edge Function) verifies it.
enum SocialAuth {
    /// The buttons are always shown in debug builds (so the screens can be reviewed); in release only when configured.
    static var showApple: Bool {
        #if DEBUG
        return true
        #else
        return OnlineConfig.appleSignInEnabled
        #endif
    }
    static var showGoogle: Bool {
        #if DEBUG
        return true
        #else
        return !OnlineConfig.googleClientID.isEmpty
        #endif
    }

    static func randomString(_ n: Int = 32) -> String {
        let chars = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        var out = ""
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<n { out.append(chars[Int.random(in: 0..<chars.count, using: &rng)]) }
        return out
    }
    static func sha256Hex(_ s: String) -> String { SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined() }
    private static func base64url(_ d: Data) -> String {
        d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /// Apple: turns the authorization result into a WordDuel session.
    static func finishApple(_ auth: ASAuthorization, nonce: String) async throws -> AccountAPI.Session {
        guard let cred = auth.credential as? ASAuthorizationAppleIDCredential, let tokenData = cred.identityToken,
              let token = String(data: tokenData, encoding: .utf8) else { throw OnlineError(message: "invalid_token") }
        let hint = cred.fullName?.givenName ?? ""
        return try await AccountAPI.oauth(provider: "apple", idToken: token, nonce: nonce, hint: hint)
    }
}

/// Google sign-in without the Google SDK: OAuth code flow with PKCE in a system web sheet, then the id_token goes to our server.
@MainActor final class GoogleSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.keyWindow ?? ASPresentationAnchor()
    }

    func signIn() async throws -> AccountAPI.Session {
        let clientID = OnlineConfig.googleClientID
        guard !clientID.isEmpty else { throw OnlineError(message: "provider_not_configured") }
        let scheme = "com.googleusercontent.apps." + clientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "")
        let redirect = scheme + ":/oauthredirect"
        let verifier = SocialAuth.randomString(64)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        let nonce = SocialAuth.randomString(32), state = SocialAuth.randomString(16)
        var c = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        c.queryItems = [
            .init(name: "client_id", value: clientID), .init(name: "redirect_uri", value: redirect), .init(name: "response_type", value: "code"),
            .init(name: "scope", value: "openid email profile"), .init(name: "code_challenge", value: challenge), .init(name: "code_challenge_method", value: "S256"),
            .init(name: "nonce", value: nonce), .init(name: "state", value: state)]
        let callback: URL = try await withCheckedThrowingContinuation { cont in
            let s = ASWebAuthenticationSession(url: c.url!, callbackURLScheme: scheme) { url, err in
                if let url { cont.resume(returning: url) } else { cont.resume(throwing: err ?? OnlineError(message: "cancelled")) }
            }
            s.presentationContextProvider = self
            s.prefersEphemeralWebBrowserSession = false
            self.session = s
            if !s.start() { cont.resume(throwing: OnlineError(message: "unavailable")) }
        }
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state, let code = items.first(where: { $0.name == "code" })?.value else { throw OnlineError(message: "invalid_token") }

        var req = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = [.init(name: "client_id", value: clientID), .init(name: "code", value: code), .init(name: "code_verifier", value: verifier),
                           .init(name: "grant_type", value: "authorization_code"), .init(name: "redirect_uri", value: redirect)]
        req.httpBody = form.percentEncodedQuery?.data(using: .utf8)
        let (data, _) = try await URLSession.shared.data(for: req)
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let idToken = o["id_token"] as? String else { throw OnlineError(message: "invalid_token") }
        return try await AccountAPI.oauth(provider: "google", idToken: idToken, nonce: nonce)
    }
}
