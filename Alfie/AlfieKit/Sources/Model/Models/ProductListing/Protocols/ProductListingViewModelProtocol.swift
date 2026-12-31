import Foundation

public protocol ProductListingViewModelProtocol: ObservableObject {
    var state: PaginatedViewState<ProductListingViewStateModel, ProductListingViewErrorType> { get }
    // A failed page request over loaded products; they stay on screen and the View surfaces this as
    // a Snackbar. Distinct from `state.error`, which is a blocking error.
    var transientError: ProductListingTransientError? { get }
    // Pull-to-refresh draws its own spinner; a refresh re-sent from the Snackbar has none.
    var isRetryingRefresh: Bool { get }
    // A first page or refresh that came back with zero products and no next page. Not a failure:
    // `state.didFail` is false, the filter bar stays and there is no Retry.
    var isNoResults: Bool { get }
    var noResultsTitle: String { get }
    var noResultsMessage: String { get }
    var isBrandListing: Bool { get }
    var products: [Product] { get }
    var wishlistContent: [SelectedProduct] { get }
    var style: ProductListingListStyle { get set }
    var showRefine: Bool { get set }
    var sortOption: String? { get set }
    var filters: ProductFilterInput? { get }
    /// Whole-collection price bounds for the Refine sheet's Price row; `nil` when the category
    /// has no filterable range — the row is then not shown.
    var priceBounds: PriceFilterBounds? { get }
    var title: String { get }
    var searchTerm: String? { get }
    var totalNumberOfProducts: Int { get }
    var showSearchButton: Bool { get }
    var isWishlistEnabled: Bool { get }

    func viewDidAppear()
    func didDisplay(_ product: Product)
    func didSelect(_ product: Product)
    func isFavoriteState(for product: Product) -> Bool
    func didTapSearch()
    func didTapBack()
    func didTapSearchBar()
    func didTapAddToWishlist(for product: Product, isFavorite: Bool)
    func setListStyle(_ style: ProductListingListStyle)
    func didApplyFilters(_ filters: ProductFilterInput?, sort: String?)
    func refresh() async
    func didDismissTransientError()
    func retryTransientError() async
    func retry() async
}
