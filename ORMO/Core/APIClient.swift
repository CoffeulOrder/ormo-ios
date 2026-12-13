import Foundation

// 인증 토큰이 유효하지 않은 401에서 refreshToken으로 한 번 갱신한다.
// 갱신도 실패하면(AUTH_003 등) 토큰을 지우고 .sessionExpired를 던진다. 호출한 화면이
// 이 에러를 직접 잡아 처리할 수도 있지만, SessionMonitor에도 알려서 다른 화면에 있어도
// RootView가 로그인 화면으로 돌려보낼 수 있게 한다.
final class APIClient {
    static let shared = APIClient()

    private let session: URLSession
    private let baseURL: URL
    private let tokenStore: TokenStore

    init(baseURL: URL = AppConfig.apiBaseURL, session: URLSession = .shared, tokenStore: TokenStore = .shared) {
        self.baseURL = baseURL
        self.session = session
        self.tokenStore = tokenStore
    }

    @discardableResult
    func send<T: Decodable>(_ endpoint: Endpoint, decodingDataAs type: T.Type) async throws -> T {
        let data = try await performWithRefresh(endpoint)
        let envelope = try decodeEnvelope(APIEnvelope<T>.self, from: data, endpoint: endpoint)
        if let lockedUntil = envelope.lockedUntil {
            throw APIError.loginLocked(until: lockedUntil)
        }
        guard envelope.code == "SUCCESS", let payload = envelope.data else {
            log(endpoint, "\(envelope.status) \(envelope.code) — \(envelope.message)")
            throw APIError.server(code: envelope.code, message: envelope.message, status: envelope.status)
        }
        log(endpoint, "\(envelope.status) SUCCESS")
        return payload
    }

    // data 필드가 없는 응답(로그아웃 등)용.
    func send(_ endpoint: Endpoint) async throws {
        let data = try await performWithRefresh(endpoint)
        let envelope = try decodeEnvelope(APIEnvelope<EmptyAPIData>.self, from: data, endpoint: endpoint)
        guard envelope.code == "SUCCESS" else {
            log(endpoint, "\(envelope.status) \(envelope.code) — \(envelope.message)")
            throw APIError.server(code: envelope.code, message: envelope.message, status: envelope.status)
        }
        log(endpoint, "\(envelope.status) SUCCESS")
    }

    private func performWithRefresh(_ endpoint: Endpoint) async throws -> Data {
        let (data, response) = try await perform(endpoint)
        guard let http = response as? HTTPURLResponse else { return data }

        guard Self.shouldRefresh(status: http.statusCode, requiresAuth: endpoint.requiresAuth, data: data) else {
            return data
        }

        guard await refreshAccessToken() else {
            log(endpoint, "401 → 토큰 갱신도 실패, 세션 만료 처리")
            tokenStore.clear()
            SessionMonitor.shared.markExpired()
            throw APIError.sessionExpired
        }
        let (retryData, _) = try await perform(endpoint)
        return retryData
    }

    static func shouldRefresh(status: Int, requiresAuth: Bool, data: Data) -> Bool {
        guard status == 401, requiresAuth else { return false }

        struct ErrorCodeBody: Decodable { let code: String }

        // U004 등 업무 오류도 401을 사용하므로 응답 코드는 그대로 호출자에게 돌려준다.
        guard let code = try? JSONDecoder().decode(ErrorCodeBody.self, from: data).code,
              !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return true
        }
        return code == "C002"
    }

    private func perform(_ endpoint: Endpoint) async throws -> (Data, URLResponse) {
        guard var components = URLComponents(url: baseURL.appendingPathComponent(endpoint.path), resolvingAgainstBaseURL: false) else {
            throw APIError.invalidURL
        }
        if !endpoint.queryItems.isEmpty {
            components.queryItems = endpoint.queryItems
        }
        guard let url = components.url else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method.rawValue
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if endpoint.requiresAuth, let accessToken = tokenStore.accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        if let idempotencyKey = endpoint.idempotencyKey {
            request.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key")
        }
        if let body = endpoint.body {
            request.httpBody = try JSONEncoder().encode(body)
        }

        do {
            return try await session.data(for: request)
        } catch {
            log(endpoint, "transport 실패 — \(error.localizedDescription)")
            throw APIError.transport(error)
        }
    }

    // refreshToken 자체를 요구 경로 없이(requiresAuth: false) 호출하므로, 이 안에서 401이 나도
    // performWithRefresh가 다시 refreshAccessToken을 부르지 않는다(무한 재시도 방지).
    private func refreshAccessToken() async -> Bool {
        guard let refreshToken = tokenStore.refreshToken else { return false }

        struct RefreshRequestBody: Encodable { let refreshToken: String }
        struct RefreshResponseData: Decodable { let accessToken: String; let refreshToken: String }

        let endpoint = Endpoint(
            method: .post,
            path: "/api/v1/auth/refresh",
            body: RefreshRequestBody(refreshToken: refreshToken),
            requiresAuth: false
        )

        do {
            let (data, _) = try await perform(endpoint)
            let envelope = try decodeEnvelope(APIEnvelope<RefreshResponseData>.self, from: data, endpoint: endpoint)
            guard envelope.code == "SUCCESS", let payload = envelope.data else {
                log(endpoint, "\(envelope.status) \(envelope.code) — \(envelope.message)")
                return false
            }
            tokenStore.save(accessToken: payload.accessToken, refreshToken: payload.refreshToken)
            log(endpoint, "\(envelope.status) SUCCESS")
            return true
        } catch {
            log(endpoint, "토큰 갱신 실패 — \(error)")
            return false
        }
    }

    private func decodeEnvelope<T: Decodable>(_ type: T.Type, from data: Data, endpoint: Endpoint) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            log(endpoint, "응답 디코딩 실패")
            throw APIError.decoding(error)
        }
    }

    // 요청 바디는 비밀번호·인증코드가 섞여 있어 남기지 않는다. 메서드·경로·결과만 찍는다.
    private func log(_ endpoint: Endpoint, _ message: String) {
        print("[API] \(endpoint.method.rawValue) \(endpoint.path) → \(message)")
    }
}
