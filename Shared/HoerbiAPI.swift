import Foundation
import CryptoKit
import Security

enum APIError: LocalizedError {
    case unauthorized
    case sessionExpired
    case message(String)

    var errorDescription: String? {
        switch self {
        case .unauthorized, .sessionExpired:
            return "Die Anmeldung ist abgelaufen. Bitte melde dich erneut an."
        case .message(let text):
            return text
        }
    }
}

enum HoerbiAPI {
    static let apiBase = "https://h3a-aax-api-prod-mvne.drei.com/frontend-api-v2"
    static let authBase = "https://auth.hoerbi.at/auth-server-v2"
    static let clientId = "hoerbi-app"
    static let clientSecret = "cJfkMy5PFv1gnYUVanaY3hOdLrN52Uw7"
    static let redirectURI = "at.hoerbi://auth/callback"
    static let callbackScheme = "at.hoerbi"

    // MARK: PKCE

    static func challenge(for verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncodedString()
    }

    static func makePKCE() -> (verifier: String, challenge: String) {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let verifier = Data(bytes).base64URLEncodedString()
        return (verifier, challenge(for: verifier))
    }

    static func authorizeURL(challenge: String) -> URL {
        var c = URLComponents(string: authBase + "/csc/oauth2/authorize")!
        c.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "all openid"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        return c.url!
    }

    // MARK: Tokens

    private struct TokenResponse: Decodable {
        let access_token: String
        let refresh_token: String?
        let expires_in: Double?
    }

    static func exchangeCode(_ code: String, verifier: String) async throws -> OAuthTokens {
        try await tokenRequest(form: [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURI,
            "code_verifier": verifier,
        ])
    }

    static func refresh(_ tokens: OAuthTokens) async throws -> OAuthTokens {
        guard let refreshToken = tokens.refreshToken else { throw APIError.sessionExpired }
        var fresh = try await tokenRequest(form: [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "scope": "all openid",
            "client_id": clientId,
            "client_secret": clientSecret,
        ])
        if fresh.refreshToken == nil { fresh.refreshToken = refreshToken }
        return fresh
    }

    private static func tokenRequest(form: [String: String]) async throws -> OAuthTokens {
        var req = URLRequest(url: URL(string: authBase + "/csc/oauth2/token")!, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        let basic = Data("\(clientId):\(clientSecret)".utf8).base64EncodedString()
        req.setValue("Basic " + basic, forHTTPHeaderField: "Authorization")

        var comps = URLComponents()
        comps.queryItems = form.map { URLQueryItem(name: $0.key, value: $0.value) }
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            if code == 400 || code == 401 { throw APIError.sessionExpired }
            throw APIError.message("Anmeldung fehlgeschlagen (\(code)).")
        }
        let resp = try JSONDecoder().decode(TokenResponse.self, from: data)
        return OAuthTokens(
            accessToken: resp.access_token,
            refreshToken: resp.refresh_token,
            expiresAt: Date().addingTimeInterval(resp.expires_in ?? 3600)
        )
    }

    // MARK: Usage data

    static func fetchSnapshot(tokens: OAuthTokens) async throws -> (UsageSnapshot, OAuthTokens) {
        var active = tokens
        if active.isExpired {
            active = try await refresh(active)
        }
        do {
            return try await loadSnapshot(tokens: active)
        } catch APIError.unauthorized {
            active = try await refresh(active)
            return try await loadSnapshot(tokens: active)
        }
    }

    private static func loadSnapshot(tokens: OAuthTokens) async throws -> (UsageSnapshot, OAuthTokens) {
        let contracts: [Contract] = try await get("/subscriptions/v2/subscriptions", token: tokens.accessToken)
        guard let contract = SnapshotMapper.activeContract(from: contracts) else {
            throw APIError.message("Kein Vertrag gefunden.")
        }
        let contractId = contract.contractId
        async let quotasTask: QuotaResponse = get("/ocs/contract/\(contractId)/quotasSummary", token: tokens.accessToken)
        async let moneyTask: MoneyBalance = get("/ocs/contract/\(contractId)/monetaryBalances", token: tokens.accessToken)
        let limitData: Data? = try? await getData("/customers/v2/service/\(contractId)/spendingLimitData", token: tokens.accessToken)

        let quotaResponse = try await quotasTask
        let money = try await moneyTask
        let snapshot = UsageSnapshot(
            contractName: contract.contractName ?? contract.product?.description ?? "Hörbi",
            msisdn: Fmt.msisdn(contract.msisdn),
            status: contract.status?.description,
            price: SnapshotMapper.price(for: contract),
            quotas: SnapshotMapper.quotas(from: quotaResponse.ocsBalanceInfoList ?? []),
            balance: SnapshotMapper.balance(from: money),
            spendingLimit: limitData.flatMap(parseSpendingLimit),
            updatedAt: Date()
        )
        return (snapshot, tokens)
    }

    // shortcut: the cost-limit response is an empty array for Hörbi prepaid accounts; the non-empty shape is not seen live, so the first limit/amount number is used.
    static func parseSpendingLimit(_ data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data),
              let items = json as? [[String: Any]], !items.isEmpty else { return nil }
        func findAmount(_ value: Any) -> Double? {
            if let dict = value as? [String: Any] {
                for (key, v) in dict {
                    let k = key.lowercased()
                    if k.contains("limit") || k.contains("amount"), !(v is Bool) {
                        if let n = v as? Double { return n }
                    }
                }
                for v in dict.values {
                    if let n = findAmount(v) { return n }
                }
            }
            if let arr = value as? [Any] {
                for v in arr {
                    if let n = findAmount(v) { return n }
                }
            }
            return nil
        }
        guard let amount = findAmount(items) else { return nil }
        return Fmt.money(amount)
    }

    private static func getData(_ path: String, token: String) async throws -> Data {
        var req = URLRequest(url: URL(string: apiBase + path)!, timeoutInterval: 20)
        req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        req.setValue("*/*", forHTTPHeaderField: "Accept")
        req.setValue("de", forHTTPHeaderField: "Accept-Language")
        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(code) else {
            throw APIError.message("Serverfehler \(code).")
        }
        return data
    }

    private static func get<T: Decodable>(_ path: String, token: String) async throws -> T {
        let data = try await getData(path, token: token)
        return try JSONDecoder().decode(T.self, from: data)
    }
}

extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
