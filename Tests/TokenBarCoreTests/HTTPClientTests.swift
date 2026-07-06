import XCTest
@testable import TokenBarCore

final class HTTPClientTests: XCTestCase {
    func testRequestDescriptionRedactsAuthorizationHeader() {
        let request = HTTPRequest(
            url: URL(string: "https://api.example.com/quota")!,
            method: "GET",
            headers: ["Authorization": "Bearer secret", "X-Test": "ok"],
            body: nil
        )

        XCTAssertEqual(request.redactedDescription, "GET https://api.example.com/quota Authorization=<redacted> X-Test=ok")
    }

    func testRequestDescriptionRedactsAPIKeyHeader() {
        let request = HTTPRequest(
            url: URL(string: "https://api.example.com/quota")!,
            method: "GET",
            headers: ["x-api-key": "secret"],
            body: nil
        )

        XCTAssertEqual(request.redactedDescription, "GET https://api.example.com/quota x-api-key=<redacted>")
    }

    func testInMemoryCredentialStoreReturnsStoredSecret() throws {
        let store = InMemoryCredentialStore(values: ["openai-main": "sk-test"])
        XCTAssertEqual(try store.secret(for: "openai-main"), "sk-test")
    }

    func testInMemoryCredentialStoreThrowsWhenMissing() {
        let store = InMemoryCredentialStore(values: [:])
        XCTAssertThrowsError(try store.secret(for: "missing")) { error in
            XCTAssertEqual(error as? CredentialError, .missingCredential("missing"))
        }
    }
}
