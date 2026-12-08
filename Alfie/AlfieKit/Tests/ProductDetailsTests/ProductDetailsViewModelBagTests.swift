import AlicerceLogging
import Combine
import CombineSchedulers
import Core
import Mocks
import Model
import TestUtils
import XCTest
@testable import ProductDetails

final class ProductDetailsViewModelBagTests: XCTestCase {
    private var sut: ProductDetailsViewModel!
    private var mockCartService: MockCartService!
    private var mockAnalytics: MockAnalyticsTracker!
    private var scheduler: TestSchedulerOf<DispatchQueue>!
    private var writes: [Write]!

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockCartService = MockCartService()
        mockAnalytics = MockAnalyticsTracker()
        scheduler = DispatchQueue.test
        writes = []
        makeSUT(product: twoColourProduct())
    }

    private func makeSUT(product: Product, cartService: CartServiceProtocol? = nil) {
        sut = ProductDetailsViewModel(
            configuration: .product(product),
            dependencies: ProductDetailsDependencyContainer(
                scheduler: scheduler.eraseToAnyScheduler(),
                productService: MockProductService(),
                webUrlProvider: MockWebUrlProvider(),
                cartService: cartService ?? mockCartService,
                wishlistService: MockWishlistService(),
                configurationService: MockConfigurationService(),
                analytics: mockAnalytics.eraseToAnyAnalyticsTracker(),
                log: Log.DummyLogger()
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
        scheduler = nil
        writes = nil
        try super.tearDownWithError()
    }

    func test_a_cart_change_notifies_the_view_models_observers() {
        var notifications = 0
        let subscription = sut.objectWillChange.sink { notifications += 1 }

        holdInBag(quantity: 3)

        XCTAssertGreaterThan(notifications, 0)
        XCTAssertEqual(sut.bagQuantity, 3)
        subscription.cancel()
    }

    func test_bag_quantity_step_tracks_the_product_tapped_even_when_the_colour_changes_before_the_write() {
        mockCartService.onSetQuantityCalled = { _, quantity in self.cartHolding(quantity: quantity) }
        holdInBag(quantity: 1)
        sut.didTapIncreaseBagQuantity()

        sut.didSelectColour(sut.variantSelection.colours[1])
        scheduler.advance(by: .milliseconds(500))

        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false)
        XCTAssertEqual(mockAnalytics.trackedProductIDs(for: .addToBag), ["product-1-sku-a"])
    }

    func test_a_step_on_a_second_colour_keeps_the_step_made_on_the_first() {
        acceptWrites()
        holdBothLinesInBag()
        sut.didTapIncreaseBagQuantity()

        sut.didSelectColour(sut.variantSelection.colours[1])
        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false)
        sut.didTapIncreaseBagQuantity()
        sut.didTapIncreaseBagQuantity()
        scheduler.advance(by: .milliseconds(500))

        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false)
        XCTAssertEqual(writes, [Write(lineId: "line-a", quantity: 2), Write(lineId: "line-b", quantity: 3)])
        XCTAssertEqual(sut.bagQuantity, 3)
    }

    func test_a_step_on_a_second_size_keeps_the_step_made_on_the_first() {
        makeSUT(product: twoSizeProduct())
        acceptWrites()
        holdBothLinesInBag()
        sut.didSelectSize(sut.variantSelection.sizes[0])
        sut.didTapIncreaseBagQuantity()

        sut.didSelectSize(sut.variantSelection.sizes[1])
        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false)
        sut.didTapIncreaseBagQuantity()
        sut.didTapIncreaseBagQuantity()
        scheduler.advance(by: .milliseconds(500))

        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false)
        XCTAssertEqual(writes, [Write(lineId: "line-a", quantity: 2), Write(lineId: "line-b", quantity: 3)])
        XCTAssertEqual(sut.bagQuantity, 3)
    }

    func test_changing_the_selection_sends_the_pending_step_without_waiting_for_the_debounce() {
        acceptWrites()
        holdBothLinesInBag()
        sut.didTapIncreaseBagQuantity()

        sut.didSelectColour(sut.variantSelection.colours[1])

        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false)
        XCTAssertEqual(writes, [Write(lineId: "line-a", quantity: 2)])
    }

    func test_changing_the_selection_with_no_pending_step_writes_nothing() {
        let write = expectation(description: "No quantity is written")
        write.isInverted = true
        mockCartService.onSetQuantityCalled = { _, _ in
            write.fulfill()
            return nil
        }
        holdBothLinesInBag()

        sut.didSelectColour(sut.variantSelection.colours[1])
        scheduler.advance(by: .milliseconds(500))

        wait(for: [write], timeout: .inverted)
        XCTAssertFalse(sut.isUpdatingBagQuantity)
    }

    func test_a_step_sent_by_a_selection_change_tracks_the_line_that_was_stepped() {
        acceptWrites()
        holdBothLinesInBag()
        sut.didSelectColour(sut.variantSelection.colours[1])
        sut.didTapIncreaseBagQuantity()

        sut.didSelectColour(sut.variantSelection.colours[0])

        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false)
        XCTAssertEqual(mockAnalytics.trackedProductIDs(for: .addToBag), ["product-1-sku-b"])
    }

    func test_leaving_the_pdp_sends_the_pending_step_without_waiting_for_the_debounce() {
        acceptWrites()
        holdBothLinesInBag()
        sut.didTapIncreaseBagQuantity()

        sut.viewDidDisappear()

        XCTAssertEmitsValueEqualTo(from: sut.$isUpdatingBagQuantity, expectedValue: false)
        XCTAssertEqual(writes, [Write(lineId: "line-a", quantity: 2)])
    }

    func test_a_step_sent_on_leaving_the_pdp_reaches_the_cart_after_the_view_model_is_released() {
        let asked = expectation(description: "The Cart is asked for the stepped quantity")
        let held = expectation(description: "The Cart holds the stepped quantity")
        let gate = ResponseGate()
        mockCartService.onSetQuantityCalled = { lineId, quantity in
            await gate.hold(signal: asked)
            return self.cartHoldingBothLines(replacing: lineId, with: quantity)
        }
        holdBothLinesInBag()
        let subscription = mockCartService.cartPublisher
            .filter { $0?.lines.map(\.quantity) == [2, 1] }
            .sink { _ in held.fulfill() }
        sut.didTapIncreaseBagQuantity()
        sut.viewDidDisappear()
        wait(for: [asked], timeout: .default)

        weak var releasedViewModel = sut
        sut = nil
        Task { await gate.open() }

        wait(for: [held], timeout: .default)
        XCTAssertNil(releasedViewModel)
        subscription.cancel()
    }

    func test_leaving_the_pdp_with_no_pending_step_writes_nothing() {
        let write = expectation(description: "No quantity is written")
        write.isInverted = true
        mockCartService.onSetQuantityCalled = { _, _ in
            write.fulfill()
            return nil
        }
        holdBothLinesInBag()

        sut.viewDidDisappear()
        scheduler.advance(by: .milliseconds(500))

        wait(for: [write], timeout: .inverted)
        XCTAssertFalse(sut.isUpdatingBagQuantity)
    }

    func test_a_step_sent_on_leaving_the_pdp_that_fails_after_release_leaves_the_cart_re_read() async throws {
        let asked = expectation(description: "The Cart is asked for the stepped quantity")
        let reRead = expectation(description: "The Cart is re-read after the failed write")
        let gate = ResponseGate()
        let bffClient = MockBFFClientService()
        let userDefaults = MockUserDefaults()
        userDefaults.forcedValueForKey["cartId"] = "cart-1"
        var reads = 0
        bffClient.onGetCartCalled = { _ in
            reads += 1
            if reads == 2 { reRead.fulfill() }
            return .fixture(lines: [.fixture(id: "line-a", variantId: "variant-a", quantity: 1)])
        }
        bffClient.onUpdateCartCalled = { _, _ in
            await gate.hold(signal: asked)
            throw BFFRequestError(type: .generic)
        }
        let cartService = CartService(bffClient: bffClient, userDefaults: userDefaults, storageKey: "cartId")
        try await cartService.fetch()
        await MainActor.run {
            makeSUT(product: twoColourProduct(), cartService: cartService)
            scheduler.advance()
            sut.didTapIncreaseBagQuantity()
            sut.viewDidDisappear()
        }
        await fulfillment(of: [asked], timeout: .default)

        await MainActor.run { sut = nil }
        await gate.open()

        await fulfillment(of: [reRead], timeout: .default)
        XCTAssertEqual(cartService.cart?.lines.map(\.quantity), [1])
    }

    private func acceptWrites() {
        mockCartService.onSetQuantityCalled = { lineId, quantity in
            self.writes.append(Write(lineId: lineId, quantity: quantity))
            return self.cartHoldingBothLines(replacing: lineId, with: quantity)
        }
    }

    private func holdBothLinesInBag() {
        mockCartService.send(
            cart: .fixture(lines: [
                .fixture(id: "line-a", variantId: "variant-a", quantity: 1),
                .fixture(id: "line-b", variantId: "variant-b", quantity: 1),
            ])
        )
        scheduler.advance()
    }

    private func cartHoldingBothLines(replacing lineId: String, with quantity: Int) -> Cart {
        let held = Dictionary(uniqueKeysWithValues: (mockCartService.cart?.lines ?? []).map { ($0.id, $0.quantity) })
        let quantityOf: (String) -> Int = { $0 == lineId ? quantity : held[$0] ?? 0 }
        return .fixture(lines: [
            .fixture(id: "line-a", variantId: "variant-a", quantity: quantityOf("line-a")),
            .fixture(id: "line-b", variantId: "variant-b", quantity: quantityOf("line-b")),
        ])
    }

    private func holdInBag(quantity: Int) {
        mockCartService.send(cart: cartHolding(quantity: quantity))
        scheduler.advance()
    }

    private func cartHolding(quantity: Int) -> Cart {
        .fixture(lines: [.fixture(id: "line-1", variantId: "variant-a", quantity: quantity)])
    }

    private func twoColourProduct() -> Product {
        let size = Product.ProductSize.fixture(id: "s", value: "S")
        let colourA = Product.Variant.fixture(
            id: "variant-a",
            sku: "sku-a",
            size: size,
            colour: .fixture(id: "a", name: "Colour A"),
            stock: 5
        )
        let colourB = Product.Variant.fixture(
            id: "variant-b",
            sku: "sku-b",
            size: size,
            colour: .fixture(id: "b", name: "Colour B"),
            stock: 5
        )
        return Product.fixture(id: "product-1", defaultVariant: colourA, variants: [colourA, colourB])
    }

    private func twoSizeProduct() -> Product {
        let colour = Product.Colour.fixture(id: "a", name: "Colour A")
        let small = Product.Variant.fixture(
            id: "variant-a",
            sku: "sku-a",
            size: .fixture(id: "s", value: "S"),
            colour: colour,
            stock: 5
        )
        let medium = Product.Variant.fixture(
            id: "variant-b",
            sku: "sku-b",
            size: .fixture(id: "m", value: "M"),
            colour: colour,
            stock: 5
        )
        return Product.fixture(id: "product-1", defaultVariant: small, variants: [small, medium])
    }
}

private struct Write: Equatable {
    let lineId: String
    let quantity: Int
}
