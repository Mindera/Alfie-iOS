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
        let domains = (plist as? [String: Any])?["com.apple.developer.associated-domains"] as? [String]

        XCTAssertEqual(domains?.contains("webcredentials:\(ThemedURL.webSiteHost)"), true)
        XCTAssertEqual(domains?.contains("applinks:\(ThemedURL.webSiteHost)"), true)
    }
}
