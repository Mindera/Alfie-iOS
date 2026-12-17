import Foundation

public protocol BFFClientServiceProtocol {
    func getHeaderNav(handle: NavigationHandle) async throws -> [NavigationItem]
    func getProduct(handle: String) async throws -> Product
    func productByBarcode(_ barcode: String) async throws -> BarcodeMatch?
    func productList(
        collectionHandle: String,
        after: String?,
        limit: Int,
        sort: String?,
        filters: ProductFilterInput?
    ) async throws -> ProductListing
    func searchProducts(
        searchTerm: String,
        after: String?,
        limit: Int,
        sort: String?,
        filters: ProductFilterInput?
    ) async throws -> ProductListing
    func suggestions(searchTerm: String, limit: Int) async throws -> SearchSuggestions
    func categoryPriceRange(collectionHandle: String) async throws -> PriceRange?
    func relatedProducts(handle: String, limit: Int) async throws -> [Product]
    func getWebViewConfig() async throws -> WebViewConfiguration
    func createCart(lines: [CartLineInput]) async throws -> Cart
    func addToCart(cartId: String, lines: [CartLineInput]) async throws -> Cart
    func removeFromCart(cartId: String, lineId: String) async throws -> Cart
    func updateCart(cartId: String, lines: [CartLineUpdate]) async throws -> Cart
    func getCart(cartId: String) async throws -> Cart
    func customerLoginMethod() async throws -> SignInMethod
    func customerLoginWithPassword(email: String, password: String) async throws -> CustomerSessionToken
    /// The platform's sign-in page to open.
    func customerLoginStart() async throws -> URL
    func customerLoginComplete(code: String, state: String) async throws -> CustomerSessionToken
    func me(authorizedBy token: CustomerSessionToken?) async throws -> Customer
    func customerLogout(token: String) async throws
    /// `handler` is awaited, before the failed call throws, with each customer token whose sign-in
    /// has ended: the BFF answered a call sent with it as unauthenticated, or its expiry date passed.
    func onSignInExpiry(_ handler: @escaping (_ customerToken: String) async -> Void)
}

public extension BFFClientServiceProtocol {
    func me() async throws -> Customer {
        try await me(authorizedBy: nil)
    }
}
