import Foundation
import Model
import XCTest

final class HostedSignInAssociatedDomainTests: XCTestCase {
    func test_the_app_is_associated_with_the_domain_hosted_sign_in_calls_back_on() throws {
        let entitlements = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../../../../Alfie/Alfie.entitlements")
            .standardizedFileURL

        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: entitlements), format: nil)

        let domains = try XCTUnwrap(
            (plist as? [String: Any])?["com.apple.developer.associated-domains"] as? [String],
            "Alfie.entitlements has no associated domains"
        )
        XCTAssertEqual(ThemedURL.webSiteHost, "alfie-web.labs.mindera.com")
        XCTAssertTrue(domains.contains("webcredentials:alfie-web.labs.mindera.com"), "\(domains)")
        XCTAssertTrue(domains.contains("applinks:alfie-web.labs.mindera.com"), "\(domains)")
    }
}
