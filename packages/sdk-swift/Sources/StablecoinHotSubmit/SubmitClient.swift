import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// swift-corelibs-foundation before 6.1 reads past the end of a bare
// `WWW-Authenticate: Bearer` header (which the API sends with 401
// invalid_token) and traps, killing the process. Apple platforms use a
// different Foundation and are unaffected.
#if canImport(FoundationNetworking) && !compiler(>=6.1)
#error("StablecoinHotSubmit on Linux requires Swift 6.1+ (FoundationNetworking crashes on 401 responses in older toolchains).")
#endif

/// Successful submission: where to send the user next and the new row id.
public struct SubmitResult: Sendable, Equatable {
    /// `/directory/submit/thanks/` for free listings, a checkout URL otherwise.
    public let redirect: String
    /// Server-assigned submission id (empty if the server omitted it).
    public let submissionId: String

    public init(redirect: String, submissionId: String) {
        self.redirect = redirect
        self.submissionId = submissionId
    }
}

/// Raised for every failure. `status` is 0 for network/timeout errors.
public struct StablecoinHotError: Error, LocalizedError, Sendable {
    public let status: Int
    /// API error code such as `rate_limited`, `invalid_payload`, `invalid_token`.
    public let code: String
    public let message: String
    /// Validation issues returned with `invalid_payload`, each as raw JSON.
    public let issues: [Data]
    /// Raw response body, or the underlying error text for transport failures.
    public let body: String

    public var errorDescription: String? {
        return "\(message) (status \(status), code \(code))"
    }

    public init(
        status: Int = 0,
        code: String = "request_failed",
        message: String = "Request failed.",
        issues: [Data] = [],
        body: String = ""
    ) {
        self.status = status
        self.code = code
        self.message = message
        self.issues = issues
        self.body = body
    }
}

/// Client for POST https://stablecoin.hot/api/v1/submit with an API token
/// created at https://stablecoin.hot/developers/. Never retries.
///
/// `@unchecked Sendable`: every stored property is an immutable `let`, and
/// `URLSession` is thread-safe but not annotated `Sendable` in
/// swift-corelibs-foundation on Linux.
public final class SubmitClient: @unchecked Sendable {
    public static let defaultBaseURL = "https://stablecoin.hot"
    private static let userAgent = "stablecoin-hot-submit-swift/0.1.0"

    private let token: String
    private let endpoint: URL
    private let timeout: TimeInterval
    private let session: URLSession

    public init(
        token: String,
        baseURL: String = SubmitClient.defaultBaseURL,
        timeout: TimeInterval = 15,
        session: URLSession? = nil
    ) throws {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw StablecoinHotError(code: "missing_token", message: "A stablecoin.hot API token is required.")
        }
        guard timeout > 0, timeout.isFinite else {
            throw StablecoinHotError(code: "invalid_argument", message: "timeout must be a positive, finite number.")
        }
        var base = baseURL
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + "/api/v1/submit"),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty
        else {
            throw StablecoinHotError(code: "invalid_argument", message: "baseURL must be an http(s) URL.")
        }
        self.token = trimmed
        self.endpoint = url
        self.timeout = timeout
        self.session = session ?? URLSession(configuration: .ephemeral)
    }

    /// Sends one submission. Throws `StablecoinHotError` on any failure.
    public func submit(_ payload: [String: Any]) async throws -> SubmitResult {
        guard JSONSerialization.isValidJSONObject(payload),
              let bodyData = try? JSONSerialization.data(withJSONObject: payload)
        else {
            throw StablecoinHotError(code: "invalid_payload", message: "Submission payload is not JSON-serializable.")
        }
        let (data, response) = try await send(makeRequest(body: bodyData))
        return try Self.parse(data: data, response: response)
    }

    private func makeRequest(body: Data) -> URLRequest {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.httpBody = body
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        return request
    }

    // Callback API: async `URLSession.data(for:)` is unavailable in
    // FoundationNetworking on Linux for Swift 5.9/5.10.
    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            return try await withCheckedThrowingContinuation { continuation in
                session.dataTask(with: request) { data, response, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else if let http = response as? HTTPURLResponse {
                        continuation.resume(returning: (data ?? Data(), http))
                    } else {
                        continuation.resume(throwing: StablecoinHotError(
                            code: "invalid_response", message: "No HTTP response from the submit API."))
                    }
                }.resume()
            }
        } catch let error as StablecoinHotError {
            throw error
        } catch let error as URLError where error.code == .timedOut {
            throw StablecoinHotError(code: "timeout", message: "Request timed out.", body: error.localizedDescription)
        } catch {
            throw StablecoinHotError(
                code: "network_error",
                message: "Could not reach stablecoin.hot.",
                body: error.localizedDescription
            )
        }
    }

    static func parse(data: Data, response: HTTPURLResponse) throws -> SubmitResult {
        let status = response.statusCode
        let raw = String(decoding: data, as: UTF8.self)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

        guard (200..<300).contains(status) else {
            let apiCode = (json?["error"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            let code = apiCode ?? "http_\(status)"
            let issues = (json?["issues"] as? [Any] ?? []).compactMap { issue -> Data? in
                guard JSONSerialization.isValidJSONObject(issue) else { return nil }
                return try? JSONSerialization.data(withJSONObject: issue)
            }
            throw StablecoinHotError(
                status: status, code: code, message: "Submission failed: \(code)", issues: issues, body: raw)
        }
        guard let redirect = json?["redirect"] as? String, !redirect.isEmpty else {
            throw StablecoinHotError(
                status: status, code: "invalid_response",
                message: "Unexpected response from the submit API.", body: raw)
        }
        return SubmitResult(redirect: redirect, submissionId: json?["submission_id"] as? String ?? "")
    }
}
