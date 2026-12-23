import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import StablecoinHotSubmit

final class StubURLProtocol: URLProtocol {
    // XCTest runs these test methods serially, so a static handler is safe here.
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = StubURLProtocol.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class SubmitClientTests: XCTestCase {
    private func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: config)
    }

    private func respond(_ status: Int, _ body: String) {
        StubURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            return (response, Data(body.utf8))
        }
    }

    private func submitError(_ payload: [String: Any] = ["name": "Acme"]) async throws -> StablecoinHotError {
        let client = try SubmitClient(token: "sh_dir_test", session: makeSession())
        do {
            _ = try await client.submit(payload)
        } catch let error as StablecoinHotError {
            return error
        }
        XCTFail("expected StablecoinHotError")
        return StablecoinHotError()
    }

    func testSubmitsWithBearerToken() async throws {
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://stablecoin.hot/api/v1/submit")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sh_dir_test")
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            return (response, Data("{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}".utf8))
        }
        let client = try SubmitClient(token: "sh_dir_test", baseURL: "https://stablecoin.hot/", session: makeSession())
        let result = try await client.submit([
            "name": "Acme",
            "tagline": "Pay bills with USDC.",
            "website": "https://acme.test",
            "categories": ["payments"],
            "contact_email": "a@acme.test",
        ])
        XCTAssertEqual(result, SubmitResult(redirect: "/directory/submit/thanks/", submissionId: "sub_1"))
    }

    func testMapsRateLimit() async throws {
        respond(429, "{\"error\":\"rate_limited\"}")
        let error = try await submitError()
        XCTAssertEqual(error.status, 429)
        XCTAssertEqual(error.code, "rate_limited")
    }

    func testExposesValidationIssues() async throws {
        respond(400, "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":[\"website\"]}]}")
        let error = try await submitError()
        XCTAssertEqual(error.code, "invalid_payload")
        XCTAssertEqual(error.issues.count, 1)
    }

    func testRejectsMalformedResponses() async throws {
        respond(200, "<html>")
        let html = try await submitError()
        XCTAssertEqual(html.code, "invalid_response")
        respond(502, "")
        let empty = try await submitError()
        XCTAssertEqual(empty.code, "http_502")
    }

    func testMapsTransportFailures() async throws {
        StubURLProtocol.handler = { _ in throw URLError(.timedOut) }
        let timeout = try await submitError()
        XCTAssertEqual(timeout.code, "timeout")
        XCTAssertEqual(timeout.status, 0)
        StubURLProtocol.handler = { _ in throw URLError(.cannotConnectToHost) }
        let network = try await submitError()
        XCTAssertEqual(network.code, "network_error")
    }

    func testRejectsNonJSONPayload() async throws {
        let error = try await submitError(["when": Date()])
        XCTAssertEqual(error.code, "invalid_payload")
    }

    /// Real socket + default URLSession: the API answers 401 with a bare
    /// `WWW-Authenticate: Bearer`, which crashed FoundationNetworking < 6.1.
    func testInvalidTokenOverRealSocket() async throws {
        let server = try OneShotHTTPServer(
            response: "HTTP/1.1 401 Unauthorized\r\nWWW-Authenticate: Bearer\r\nContent-Type: application/json\r\n"
                + "Content-Length: 25\r\nConnection: close\r\n\r\n{\"error\":\"invalid_token\"}"
        )
        let client = try SubmitClient(token: "sh_dir_bad", baseURL: "http://127.0.0.1:\(server.port)", timeout: 5)
        do {
            _ = try await client.submit(["name": "Acme"])
            XCTFail("expected StablecoinHotError")
        } catch let error as StablecoinHotError {
            XCTAssertEqual(error.status, 401)
            XCTAssertEqual(error.code, "invalid_token")
        }
        let request = server.receivedRequest()
        XCTAssertTrue(request.hasPrefix("POST /api/v1/submit "), request)
        XCTAssertTrue(request.contains("Bearer sh_dir_bad"), request)
    }

    func testValidatesArguments() {
        XCTAssertThrowsError(try SubmitClient(token: "  "))
        XCTAssertThrowsError(try SubmitClient(token: "t", timeout: 0))
        XCTAssertThrowsError(try SubmitClient(token: "t", baseURL: "ftp://x"))
        XCTAssertThrowsError(try SubmitClient(token: "t", baseURL: "not a url"))
    }
}
