import AlicerceLogging
import Combine
import CombineSchedulers
import Mocks
import Model
import TestUtils
import XCTest
@testable import ProductDetails

final class ProductDetailsViewModelBagTests: XCTestCase {
    private var sut: ProductDetailsViewModel!
    private var mockCartService: MockCartService!
    private var mockAnalytics: MockAnalyticsTracker!
    private var mockLogger: MockLogger!
    private var scheduler: TestSchedulerOf<DispatchQueue>!
    private var quantityUpdates: [QuantityUpdate]!

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockCartService = MockCartService()
        mockAnalytics = MockAnalyticsTracker()
        mockLogger = MockLogger()
        scheduler = DispatchQueue.test
        quantityUpdates = []
    }

    private func makeSUT(product: Product = .twoColours()) {
        sut = ProductDetailsViewModel(
            configuration: .product(product),
            dependencies: ProductDetailsDependencyContainer(
                scheduler: scheduler.eraseToAnyScheduler(),
                productService: MockProductService(),
                webUrlProvider: MockWebUrlProvider(),
                cartService: mockCartService,
                wishlistService: MockWishlistService(),
                configurationService: MockConfigurationService(),
                analytics: mockAnalytics.eraseToAnyAnalyticsTracker(),
                log: mockLogger
            ),
            goBackAction: {},
            openWebfeatureAction: { _ in },
            openProductAction: { _ in }
        )
    }

    override func tearDownWithError() throws {
        sut = nil
        mockCartService = nil
        mockAnalytics = nil
        mockLogger = nil
        scheduler = nil
        quantityUpdates = nil
        try super.tearDownWithError()
    }

    func test_a_cart_change_notifies_the_view_models_observers() {
        makeSUT()
        var notifications = 0
        let subscription = sut.objectWillChange.sink { notifications += 1 }

        holdInBag(lineA: 3)

        XCTAssertGreaterThan(notifications, 0)
        XCTAssertEqual(sut.bagQuantity, 3)
        subscription.cancel()
    }

    func test_a_step_on_a_second_colour_keeps_the_step_made_on_the_first() {
        makeSUT()
        stepLineA(thenMoveToLineB: { sut.didSelectColour(sut.variantSelection.colours[1]) })

        sut.didTapIncreaseBagQuantity()

        elapseDebounce()
        waitForTheQuantityUpdate()
        XCTAssertEqual(quantityUpdates, [.init(lineId: "line-a", quantity: 2), .init(lineId: "line-b", quantity: 2)])
        XCTAssertEqual(sut.bagQuantity, 2)
    }

    func test_a_step_on_a_second_size_keeps_the_step_made_on_the_first() {
        makeSUT(product: .twoSizes())
        sut.didSelectSize(sut.variantSelection.sizes[0])
        stepLineA(thenMoveToLineB: { sut.didSelectSize(sut.variantSelection.sizes[1]) })

        sut.didTapIncreaseBagQuantity()

        elapseDebounce()
        waitForTheQuantityUpdate()
        XCTAssertEqual(quantityUpdates, [.init(lineId: "line-a", quantity: 2), .init(lineId: "line-b", quantity: 2)])
        XCTAssertEqual(sut.bagQuantity, 2)
    }

    func test_a_step_on_the_new_line_is_refused_while_the_pending_step_is_sent() async {
        makeSUT()
        let gate = await moveToLineBWhileTheStepOnLineAIsSent()

        sut.didTapIncreaseBagQuantity()

        XCTAssertTrue(sut.isUpdatingBagQuantity)
        XCTAssertEqual(sut.bagQuantity, 1)
        waitForTheQuantityUpdate(afterTrigger: { Task { await gate.open() } })
    }

    func test_a_refused_step_on_the_new_line_sends_no_write_after_the_pending_step_lands() async {
        makeSUT()
        let gate = await moveToLineBWhileTheStepOnLineAIsSent()

        sut.didTapIncreaseBagQuantity()

        waitForTheQuantityUpdate(afterTrigger: { Task { await gate.open() } })
        elapseDebounce()
        XCTAssertEqual(quantityUpdates, [.init(lineId: "line-a", quantity: 2)])
    }

    func test_changing_the_selection_sends_the_pending_step_at_once() {
        makeSUT()
        recordQuantityUpdates()
        holdInBag()
        sut.didTapIncreaseBagQuantity()

        sut.didSelectColour(sut.variantSelection.colours[1])

        waitForTheQuantityUpdate()
        XCTAssertEqual(quantityUpdates, [.init(lineId: "line-a", quantity: 2)])
    }

    func test_changing_the_selection_with_no_pending_step_writes_nothing() {
        makeSUT()
        let update = expectNoQuantityUpdate()
        holdInBag()

        sut.didSelectColour(sut.variantSelection.colours[1])

        assertNothingIsWritten(update)
    }

    func test_a_step_sent_by_a_selection_change_tracks_the_line_that_was_stepped() {
        makeSUT()
        recordQuantityUpdates()
        holdInBag()
        sut.didSelectColour(sut.variantSelection.colours[1])
        sut.didTapIncreaseBagQuantity()

        sut.didSelectColour(sut.variantSelection.colours[0])

        waitForTheQuantityUpdate()
        XCTAssertEqual(mockAnalytics.trackedProductIDs(for: .addToBag), ["product-1-sku-b"])
    }

    func test_leaving_the_pdp_sends_the_pending_step_at_once() {
        makeSUT()
        recordQuantityUpdates()
        holdInBag()
        sut.didTapIncreaseBagQuantity()

        sut.viewDidDisappear()

        waitForTheQuantityUpdate()
        XCTAssertEqual(quantityUpdates, [.init(lineId: "line-a", quantity: 2)])
    }

    func test_leaving_the_pdp_with_no_pending_step_writes_nothing() {
        makeSUT()
        let update = expectNoQuantityUpdate()
        holdInBag()

        sut.viewDidDisappear()

        assertNothingIsWritten(update)
    }

    func test_a_step_sent_on_leaving_the_pdp_outlives_the_view_model() async {
        makeSUT()
        let asked = expectation(description: "The Cart is asked for the stepped quantity")
        let gate = ResponseGate()
        recordQuantityUpdates(heldBy: (gate, asked))
        holdInBag()
        sut.didTapIncreaseBagQuantity()
        sut.viewDidDisappear()
        await fulfillment(of: [asked], timeout: .default)
        weak var viewModel = sut

        sut = nil

        XCTAssertEmitsValueEqualTo(
            from: mockCartService.cartPublisher.map { $0?.lines.map(\.quantity) },
            expectedValue: [2, 1],
            afterTrigger: { Task { await gate.open() } }
        )
        XCTAssertNil(viewModel)
    }

    func test_a_failed_step_sent_on_leaving_the_pdp_outlives_the_view_model() async {
        makeSUT()
        let asked = expectation(description: "The Cart is asked for the stepped quantity")
        let logged = expectation(description: "The failed quantity update is logged")
        let gate = ResponseGate()
        recordQuantityUpdates(heldBy: (gate, asked), failing: true)
        mockLogger.onLogCalled = { level, _ in
            if level == .error { logged.fulfill() }
        }
        holdInBag()
        sut.didTapIncreaseBagQuantity()
        sut.viewDidDisappear()
        await fulfillment(of: [asked], timeout: .default)
        weak var viewModel = sut

        sut = nil

        await gate.open()
        await fulfillment(of: [logged], timeout: .default)
        XCTAssertNil(viewModel)
        XCTAssertEqual(quantityUpdates, [.init(lineId: "line-a", quantity: 2)])
    }

    private func stepLineA(thenMoveToLineB move: () -> Void) {
        recordQuantityUpdates()
        holdInBag()
        sut.didTapIncreaseBagQuantity()
        move()
        waitForTheQuantityUpdate()
    }

    private func moveToLineBWhileTheStepOnLineAIsSent() async -> ResponseGate {
        let asked = expectation(description: "The Cart is asked for the stepped quantity")
        let gate = ResponseGate()
        recordQuantityUpdates(heldBy: (gate, asked))
        holdInBag()
        sut.didTapIncreaseBagQuantity()
        sut.didSelectColour(sut.variantSelection.colours[1])
        await fulfillment(of: [asked], timeout: .default)
        return gate
    }

    private func recordQuantityUpdates(
        heldBy hold: (gate: ResponseGate, asked: XCTestExpectation)? = nil,
        failing: Bool = false
    ) {
        mockCartService.onSetQuantityCalled = { lineId, quantity in
            self.quantityUpdates.append(QuantityUpdate(lineId: lineId, quantity: quantity))
            if let hold {
                await hold.gate.hold(signal: hold.asked)
            }
            if failing {
                throw BFFRequestError(type: .generic)
            }
            return self.cartAfterSetting(lineId, to: quantity)
        }
    }

    private func expectNoQuantityUpdate() -> XCTestExpectation {
        let update = expectation(description: "No quantity is written")
        update.isInverted = true
        mockCartService.onSetQuantityCalled = { _, _ in
            update.fulfill()
            return nil
        }
        return update
    }

    private func assertNothingIsWritten(
        _ update: XCTestExpectation,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        elapseDebounce()
        wait(for: [update], timeout: .inverted)
        XCTAssertFalse(sut.isUpdatingBagQuantity, file: file, line: line)
    }

    private func waitForTheQuantityUpdate(afterTrigger trigger: @escaping () -> Void = {}) {
        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false, afterTrigger: trigger)
    }

    private func elapseDebounce() {
        scheduler.advance(by: .milliseconds(500))
    }

    private func holdInBag(lineA: Int = 1, lineB: Int = 1) {
        mockCartService.send(cart: cart(lineA: lineA, lineB: lineB))
        scheduler.advance()
    }

    private func cartAfterSetting(_ lineId: String, to quantity: Int) -> Cart {
        let held = mockCartService.cart?.lines ?? []
        let quantityOf: (String) -> Int = { id in
            id == lineId ? quantity : held.first { $0.id == id }?.quantity ?? 0
        }
        return cart(lineA: quantityOf("line-a"), lineB: quantityOf("line-b"))
    }

    private func cart(lineA: Int, lineB: Int) -> Cart {
        .fixture(lines: [
            .fixture(id: "line-a", variantId: "variant-a", quantity: lineA),
            .fixture(id: "line-b", variantId: "variant-b", quantity: lineB),
        ])
    }
}

private struct QuantityUpdate: Equatable {
    let lineId: String
    let quantity: Int
}

private extension Product {
    static func twoColours() -> Product {
        let size = ProductSize.fixture(id: "s", value: "S")
        let colourA = Variant.fixture(
            id: "variant-a",
            sku: "sku-a",
            size: size,
            colour: .fixture(id: "a", name: "Colour A"),
            stock: 5
        )
        let colourB = Variant.fixture(
            id: "variant-b",
            sku: "sku-b",
            size: size,
            colour: .fixture(id: "b", name: "Colour B"),
            stock: 5
        )
        return .fixture(id: "product-1", defaultVariant: colourA, variants: [colourA, colourB])
    }

    static func twoSizes() -> Product {
        let colour = Colour.fixture(id: "a", name: "Colour A")
        let small = Variant.fixture(
            id: "variant-a",
            sku: "sku-a",
            size: .fixture(id: "s", value: "S"),
            colour: colour,
            stock: 5
        )
        let medium = Variant.fixture(
            id: "variant-b",
            sku: "sku-b",
            size: .fixture(id: "m", value: "M"),
            colour: colour,
            stock: 5
        )
        return .fixture(id: "product-1", defaultVariant: small, variants: [small, medium])
    }
}

