import Foundation

public struct HTTPRequest: Equatable, Sendable {
    public let url: URL
    public let method: String
    public let headers: [String: String]
    public let body: Data?

    public init(url: URL, method: String = "GET", headers: [String: String] = [:], body: Data? = nil) {
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
    }

    public var redactedDescription: String {
        let headerText = headers
            .sorted { $0.key < $1.key }
            .map { key, value in
                Self.isSensitiveHeader(key) ? "\(key)=<redacted>" : "\(key)=\(value)"
            }
            .joined(separator: " ")
        return "\(method) \(url.absoluteString) \(headerText)".trimmingCharacters(in: .whitespaces)
    }

    private static func isSensitiveHeader(_ key: String) -> Bool {
        key.caseInsensitiveCompare("Authorization") == .orderedSame ||
            key.caseInsensitiveCompare("x-api-key") == .orderedSame
    }
}

public struct HTTPResponse: Equatable, Sendable {
    public let statusCode: Int
    public let data: Data
    public let headers: [String: String]

    public init(statusCode: Int, data: Data, headers: [String: String] = [:]) {
        self.statusCode = statusCode
        self.data = data
        self.headers = headers
    }
}

public enum HTTPClientError: Error, Equatable, Sendable {
    case transport(String)
    case invalidResponse
}

public protocol HTTPClient: Sendable {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}

public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        request.headers.forEach { urlRequest.setValue($0.value, forHTTPHeaderField: $0.key) }

        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw HTTPClientError.invalidResponse
            }
            let headers = httpResponse.allHeaderFields.reduce(into: [String: String]()) { result, item in
                if let key = item.key as? String {
                    result[key] = String(describing: item.value)
                }
            }
            return HTTPResponse(statusCode: httpResponse.statusCode, data: data, headers: headers)
        } catch let error as HTTPClientError {
            throw error
        } catch {
            throw HTTPClientError.transport(error.localizedDescription)
        }
    }
}

public final class FixtureHTTPClient: HTTPClient, @unchecked Sendable {
    public private(set) var requests: [HTTPRequest] = []
    private let lock = NSLock()
    private let response: Result<HTTPResponse, Error>

    public init(response: Result<HTTPResponse, Error>) {
        self.response = response
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        lock.withLock {
            requests.append(request)
        }

        return try response.get()
    }
}
