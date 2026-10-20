import Foundation

/// URLProtocol stub. Use only from `.serialized` suites: the handler is global.
final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    struct Response {
        var status: Int = 200
        var headers: [String: String] = ["Content-Type": "application/json"]
        var body: Data = Data()
        var delay: TimeInterval = 0

        static func json(_ object: Any, status: Int = 200, delay: TimeInterval = 0) -> Response {
            Response(status: status, body: try! JSONSerialization.data(withJSONObject: object), delay: delay)
        }
    }

    nonisolated(unsafe) static var handler: (URLRequest) -> Response = { _ in Response(status: 500) }
    nonisolated(unsafe) static var requests: [URLRequest] = []
    private static let lock = NSLock()

    static func reset(_ handler: @escaping (URLRequest) -> Response) {
        lock.withLock {
            self.handler = handler
            requests = []
        }
    }

    static var recorded: [URLRequest] { lock.withLock { requests } }

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var request = self.request
        if request.httpBody == nil, let stream = request.httpBodyStream {
            request.httpBody = Self.read(stream)
        }
        let response = Self.lock.withLock {
            Self.requests.append(request)
            return Self.handler(request)
        }
        let deliver = { [self] in
            let http = HTTPURLResponse(url: request.url!, statusCode: response.status, httpVersion: "HTTP/1.1", headerFields: response.headers)!
            client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: response.body)
            client?.urlProtocolDidFinishLoading(self)
        }
        if response.delay > 0 {
            DispatchQueue.global().asyncAfter(deadline: .now() + response.delay, execute: deliver)
        } else {
            deliver()
        }
    }

    override func stopLoading() {}

    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let n = stream.read(&buffer, maxLength: buffer.count)
            if n <= 0 { break }
            data.append(buffer, count: n)
        }
        return data
    }
}

extension URLRequest {
    var formBody: [String: String] {
        guard let body = httpBody, let s = String(data: body, encoding: .utf8) else { return [:] }
        var result: [String: String] = [:]
        for pair in s.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1).map { String($0).removingPercentEncoding ?? String($0) }
            if kv.count == 2 { result[kv[0]] = kv[1] }
        }
        return result
    }
}
