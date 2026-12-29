import Foundation
import Model

public class MockBFFClientService: BFFClientServiceProtocol {
    public init() { }

    public var onGetHeaderNavCalled: ((NavigationHandle) throws -> [NavigationItem])?
    public func getHeaderNav(handle: NavigationHandle) async throws -> [NavigationItem] {
        try onGetHeaderNavCalled?(handle) ?? []
    }

    public var onGetProductCalled: ((String) async throws -> Product)?
    public func getProduct(handle: String) async throws -> Product {
        guard let product = try await onGetProductCalled?(handle) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return product
    }

    public var onProductByBarcodeCalled: ((String) async throws -> BarcodeMatch?)?
    public func productByBarcode(_ barcode: String) async throws -> BarcodeMatch? {
        // `nil` is a real answer — no Product carries that Barcode — so the closure is unwrapped
        // rather than its result. Otherwise an unset stub reads as a deliberate no-match, and a
        // lookup test passes without ever being configured.
        guard let onProductByBarcodeCalled else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return try await onProductByBarcodeCalled(barcode)
    }

    public var onProductListCalled: ((String, String?, Int, String?, ProductFilterInput?) throws -> ProductListing)?
    public func productList(collectionHandle: String, after: String?, limit: Int, sort: String?, filters: ProductFilterInput?) async throws -> ProductListing {
        guard let productListing = try onProductListCalled?(collectionHandle, after, limit, sort, filters) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return productListing
    }

    public var onSearchProductsCalled: ((String, String?, Int, String?, ProductFilterInput?) throws -> ProductListing)?
    public func searchProducts(searchTerm: String, after: String?, limit: Int, sort: String?, filters: ProductFilterInput?) async throws -> ProductListing {
        guard let productListing = try onSearchProductsCalled?(searchTerm, after, limit, sort, filters) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return productListing
    }

    public var onSuggestionsCalled: ((String, Int) async throws -> SearchSuggestions)?
    public func suggestions(searchTerm: String, limit: Int) async throws -> SearchSuggestions {
        guard let suggestions = try await onSuggestionsCalled?(searchTerm, limit) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return suggestions
    }

    public var onCategoryPriceRangeCalled: ((String) throws -> PriceRange?)?
    public func categoryPriceRange(collectionHandle: String) async throws -> PriceRange? {
        try onCategoryPriceRangeCalled?(collectionHandle)
    }

    public var onRelatedProductsCalled: ((String, Int) async throws -> [Product])?
    public func relatedProducts(handle: String, limit: Int) async throws -> [Product] {
        guard let products = try await onRelatedProductsCalled?(handle, limit) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return products
    }

    public var onGetWebViewConfigCalled: (() throws -> WebViewConfiguration)?
    public func getWebViewConfig() async throws -> WebViewConfiguration {
        guard let config = try onGetWebViewConfigCalled?() else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return config
    }

    public var onCreateCartCalled: (([CartLineInput]) async throws -> Cart)?
    public func createCart(lines: [CartLineInput]) async throws -> Cart {
        guard let cart = try await onCreateCartCalled?(lines) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return cart
    }

    public var onAddToCartCalled: ((String, [CartLineInput]) async throws -> Cart)?
    public func addToCart(cartId: String, lines: [CartLineInput]) async throws -> Cart {
        guard let cart = try await onAddToCartCalled?(cartId, lines) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return cart
    }

    public var onRemoveFromCartCalled: ((String, String) throws -> Cart)?
    public func removeFromCart(cartId: String, lineId: String) async throws -> Cart {
        guard let cart = try onRemoveFromCartCalled?(cartId, lineId) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return cart
    }

    public var onUpdateCartCalled: ((String, [CartLineUpdate]) async throws -> Cart)?
    public func updateCart(cartId: String, lines: [CartLineUpdate]) async throws -> Cart {
        guard let cart = try await onUpdateCartCalled?(cartId, lines) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return cart
    }

    /// `async` like the two cart mutations above, so a test can hold a read open and start a write
    /// against it. A synchronous closure still converts, so plain stubs are unaffected.
    public var onGetCartCalled: ((String) async throws -> Cart)?
    public func getCart(cartId: String) async throws -> Cart {
        guard let cart = try await onGetCartCalled?(cartId) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return cart
    }

    public var onCustomerLoginMethodCalled: (() async throws -> SignInMethod)?
    public func customerLoginMethod() async throws -> SignInMethod {
        guard let method = try await onCustomerLoginMethodCalled?() else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return method
    }

    public var onCustomerLoginWithPasswordCalled: ((String, String) async throws -> CustomerSessionToken)?
    public func customerLoginWithPassword(email: String, password: String) async throws -> CustomerSessionToken {
        guard let token = try await onCustomerLoginWithPasswordCalled?(email, password) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return token
    }

    public var onCustomerLoginStartCalled: (() async throws -> URL)?
    public func customerLoginStart() async throws -> URL {
        guard let url = try await onCustomerLoginStartCalled?() else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return url
    }

    public var onCustomerLoginCompleteCalled: ((String, String) async throws -> CustomerSessionToken)?
    public func customerLoginComplete(code: String, state: String) async throws -> CustomerSessionToken {
        guard let token = try await onCustomerLoginCompleteCalled?(code, state) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return token
    }

    public var onMeCalled: (() async throws -> Customer)?
    public func me(authorizedBy token: CustomerSessionToken?) async throws -> Customer {
        guard let customer = try await onMeCalled?() else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return customer
    }

    public var onCustomerLogoutCalled: ((String) async throws -> Void)?
    public func customerLogout(token: String) async throws {
        try await onCustomerLogoutCalled?(token)
    }

    public var onSignInExpiryCalled: ((@escaping (String) async -> Void) -> Void)?
    public func onSignInExpiry(_ handler: @escaping (String) async -> Void) {
        onSignInExpiryCalled?(handler)
    }
}
