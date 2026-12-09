import Foundation

struct HTTPResponse: Sendable {
    var status: Int
    var body = Data()
}

typealias HTTPTransport = @Sendable (URLRequest) async throws -> HTTPResponse

enum HTTP {
    static let live: HTTPTransport = { request in
        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        return HTTPResponse(status: (response as? HTTPURLResponse)?.statusCode ?? 0, body: data)
    }
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.connectionProxyDictionary = [:]
        config.httpCookieStorage = nil; config.urlCache = nil
        return URLSession(configuration: config)
    }()
    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? { nil }
    }

    static func url(_ base: String, _ params: [(String, String)] = []) -> URL {
        var c = URLComponents(string: base)!
        if !params.isEmpty { c.queryItems = params.map { URLQueryItem(name: $0.0, value: $0.1) } }
        c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return c.url!
    }

    static func request(_ url: URL) -> URLRequest {
        var r = URLRequest(url: url, timeoutInterval: 30)
        r.setValue("MyCalendar-Shufang/1.0", forHTTPHeaderField: "User-Agent")
        return r
    }
}
