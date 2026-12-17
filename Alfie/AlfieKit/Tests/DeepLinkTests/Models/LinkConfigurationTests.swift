import Model
import XCTest
@testable import DeepLink

final class LinkConfigurationTests: XCTestCase {
    private let sut = LinkConfiguration()

    func test_supports_a_known_scheme_and_host() throws {
        let url = try XCTUnwrap(URL(string: "https://\(ThemedURL.preferredHost)/product/1"))
        XCTAssertTrue(sut.isURLSupported(url))
    }

    func test_does_not_support_about_blank() throws {
        let url = try XCTUnwrap(URL(string: "about:blank"))
        XCTAssertFalse(sut.isURLSupported(url))
    }

    func test_does_not_support_a_url_with_no_host() throws {
        let url = try XCTUnwrap(URL(string: "alfie:/product/1"))
        XCTAssertFalse(sut.isURLSupported(url))
    }
}
