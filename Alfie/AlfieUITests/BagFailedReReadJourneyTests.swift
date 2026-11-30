import AccessibilityIdentifiers
import TestSeed
import XCTest

final class BagFailedReReadJourneyTests: AlfieUITestCase {
    /// `AlfieUI.xctestplan` forwards `ALFIE_BFF_BASE_URL`; an empty or un-expanded (`$(…)`) value
    /// means it was not set.
    private static var bffBaseURL: String {
        let value = ProcessInfo.processInfo.environment["ALFIE_BFF_BASE_URL"]
        if let value, !value.isEmpty, !value.hasPrefix("$(") {
            return value
        }
        return "http://localhost:3000"
    }

    private var proxy: BFFFaultProxy!
    private var proxyURL: URL!

    override var launchEnvironment: [String: String] {
        [UITestSignal.bffBaseURLEnvironmentKey: proxyURL.absoluteString]
    }

    override func setUpWithError() throws {
        proxy = try BFFFaultProxy(upstream: try XCTUnwrap(URL(string: Self.bffBaseURL)))
        proxyURL = try proxy.start()
        try super.setUpWithError()
    }

    override func tearDownWithError() throws {
        proxy?.stop()
        proxy = nil
        proxyURL = nil
        try super.tearDownWithError()
    }

    func testBagFailedReReadJourney() throws {
        let pdp = ProductDetailsPage(app: app)
        let bag = BagPage(app: app)
        let shop = ShopPage(app: app)
        let snackbar = SnackbarPage(app: app)

        XCTContext.runActivity(named: "Add the in-stock variant and see its line in the Bag") { _ in
            waitFor(bag.tab, "The tab bar should be up before the deep link is opened")
            pdp.open(
                handle: SeedAnchors.InStockVariants.productSlug,
                variantId: SeedAnchors.InStockVariants.variantIds[0]
            )
            pdp.assertVisible(timeout: .deepLinkRelaunch)
            waitFor(pdp.addToBagButton, "The PDP should show Add to Bag")
            pdp.tapAddToBag()
            waitFor(snackbar.text, timeout: .bffWrite, "A Snackbar should confirm the add")
            bag.open()
            waitFor(bag.lineItems.firstMatch, timeout: .bffWrite, "The Bag should show the line just added")
        }

        XCTContext.runActivity(named: "A failed re-read keeps the line and says why") { _ in
            shop.open()
            proxy.cut()
            bag.open()

            waitFor(snackbar.text, timeout: .bffRead, "A Snackbar should report the failed re-read")
            XCTAssertEqual(snackbar.text.label, "Something went wrong", "A dropped connection reads as the generic failure")
            XCTAssertEqual(bag.lineItems.count, 1, "The line should stay on screen through the failed re-read")
            XCTAssertFalse(bag.errorView.exists, "A failed re-read over a line must not be a Blocking error")
        }

        XCTContext.runActivity(named: "Leaving the Bag clears the Snackbar, and the next re-read succeeds") { _ in
            shop.open()
            proxy.restore()
            bag.open()

            waitFor(bag.lineItems.firstMatch, timeout: .bffRead, "The Bag should still show the line")
            XCTAssertFalse(snackbar.text.exists, "An old failure should not show up after the Bag was left")
        }

        XCTContext.runActivity(named: "A failed re-read over an empty Bag is a Blocking error") { _ in
            bag.removeLine(bag.lineItems.firstMatch)
            waitFor(bag.emptyState, timeout: .bffWrite, "Removing the only line should show the empty state")
            shop.open()
            proxy.cut()
            bag.open()

            waitFor(bag.errorView, timeout: .bffRead, "With no line to keep, the failed re-read should block")
            XCTAssertFalse(bag.emptyState.exists, "The Bag must not claim to be empty when it could not check")
        }

        XCTContext.runActivity(named: "Retry recovers to the empty Bag") { _ in
            proxy.restore()
            bag.tapRetry()

            waitFor(bag.emptyState, timeout: .bffRead, "Retry should read again and show the empty Bag")
        }
    }
}
