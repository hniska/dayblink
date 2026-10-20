import Foundation

/// Sends authorized requests to Google APIs.
/// Logs the endpoint without IDs, the status and the time. For errors, it also logs Google's error reason.
/// It does not log request bodies or successful response bodies.
struct GoogleAPIClient: Sendable {
    let auth: any GoogleAuthProviding
    let transport: any HTTPTransport
    let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let s = try decoder.singleValueContainer().decode(String.self)
            if let date = GoogleDateParser.instant(s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date"))
        }
        return d
    }()

    init(auth: any GoogleAuthProviding, transport: any HTTPTransport = URLSessionTransport()) {
        self.auth = auth
        self.transport = transport
    }

    func get<T: Decodable>(_ url: URL, as type: T.Type = T.self) async throws -> T {
        let data = try await send(URLRequest(url: url))
        return try decode(data)
    }

    func send<Body: Encodable, T: Decodable>(
        _ method: String, _ url: URL, body: Body, as type: T.Type = T.self
    ) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return try decode(try await send(request))
    }

    func decode<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw GoogleError.decoding(String(describing: type(of: error)))
        }
    }

    /// Adds the Bearer token. On 401: force a token refresh and try one more time.
    func send(_ request: URLRequest) async throws -> Data {
        let token = try await auth.validAccessToken(forceRefresh: false)
        let (data, response) = try await perform(request, token: token)
        if response.statusCode == 401 {
            let fresh = try await auth.validAccessToken(forceRefresh: true)
            let (retryData, retryResponse) = try await perform(request, token: fresh)
            if retryResponse.statusCode == 401 { throw GoogleError.unauthorized }
            try Self.check(retryResponse)
            return retryData
        }
        try Self.check(response)
        return data
    }

    private func perform(_ request: URLRequest, token: String) async throws -> (Data, HTTPURLResponse) {
        var request = request
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let method = request.httpMethod ?? "GET"
        let endpoint = APILog.endpoint(request.url)
        let started = Date()
        do {
            let (data, response) = try await transport.send(request)
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            if (200..<300).contains(response.statusCode) {
                APILog.logger.debug("\(method, privacy: .public) \(endpoint, privacy: .public) → \(response.statusCode) in \(ms) ms")
            } else {
                let reason = APILog.errorSummary(data) ?? "no Google error body"
                APILog.logger.error("\(method, privacy: .public) \(endpoint, privacy: .public) → HTTP \(response.statusCode) in \(ms) ms: \(reason, privacy: .public)")
            }
            return (data, response)
        } catch let error as URLError {
            APILog.logger.error("\(method, privacy: .public) \(endpoint, privacy: .public) → network error \(error.code.rawValue): \(error.localizedDescription, privacy: .public)")
            throw GoogleError.from(error)
        }
    }

    static func check(_ response: HTTPURLResponse) throws {
        switch response.statusCode {
        case 200..<300: return
        case 401: throw GoogleError.unauthorized
        case 429: throw GoogleError.rateLimited(retryAfter: retryAfter(response))
        case 403:
            // Google can send rate limits as 403 (userRateLimitExceeded) too.
            throw GoogleError.http(status: 403)
        case 500...599: throw GoogleError.server(status: response.statusCode)
        default: throw GoogleError.http(status: response.statusCode)
        }
    }

    static func retryAfter(_ response: HTTPURLResponse) -> TimeInterval? {
        guard let value = response.value(forHTTPHeaderField: "Retry-After") else { return nil }
        if let seconds = TimeInterval(value) { return seconds }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter.date(from: value).map { max(0, $0.timeIntervalSinceNow) }
    }
}

enum GoogleDateParser {
    /// RFC 3339 instant, with or without fractional seconds.
    static func instant(_ s: String) -> Date? {
        if let d = try? Date(s, strategy: .iso8601) { return d }
        return try? Date(s, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    }
}
