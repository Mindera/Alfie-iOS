import Combine
import Core
import Foundation
import Model
import SharedUI
import SwiftUI

// MARK: - ProductListingViewModel

public final class ProductListingViewModel: ProductListingViewModelProtocol {
    private struct MissingListingKey: Error {}

    private let dependencies: ProductListingDependencyContainer
    private let category: String?
    private let query: String?
    private let brand: BrandSuggestion?
    private let mode: ProductListingViewMode
    @Published public var style: ProductListingListStyle
    @Published public var showRefine = false
    @Published public var sortOption: String?
    // Populated by the Refine sheet. Price is the only dimension the sheet exposes today; the
    // rest of `ProductFilterInput` waits on a BFF facet API.
    @Published public internal(set) var filters: ProductFilterInput?
    // Whole-collection price bounds for the Refine sheet's Price row. A plain optional rather
    // than a `ViewState`: the design has no loading or error affordance for it, and an absent
    // range is a legitimate answer — both cases simply mean the Price row is not shown.
    @Published public internal(set) var priceBounds: PriceFilterBounds?
    @Published public private(set) var wishlistContent: [SelectedProduct]
    private let navigate: (ProductListingRoute) -> Void
    private let searchNavigation: ProductListingSearchNavigation
    @Published public private(set) var state: PaginatedViewState<
        ProductListingViewStateModel, ProductListingViewErrorType
    >
    @Published public private(set) var transientError: ProductListingTransientError?
    @Published public private(set) var isRetryingRefresh = false

    private var pager: ProductListingPager

    // The bounds query is fired at most once per screen, whatever it returns.
    private var didRequestPriceBounds = false

    public enum Constants {
        public static let defaultSkeletonItemsSize = 12
    }

    public var products: [Product] {
        state.value?.products ?? []
    }

    public var title: String {
        state.value?.title ?? ""
    }

    public var searchTerm: String? {
        mode == .searchResults ? brand?.name ?? query : nil
    }

    public var totalNumberOfProducts: Int {
        pager.pagination?.totalCount ?? 0
    }

    public var showSearchButton: Bool {
        !(state.isLoadingFirstPage || mode == .searchResults)
    }

    public var isNoResults: Bool {
        pager.isNoResults
    }

    public var noResultsTitle: String {
        guard let noResultsSearchTerm else { return L10n.Plp.NoResults.title }
        return L10n.Search.Screen.NoResultsView.term(noResultsSearchTerm)
    }

    public var noResultsMessage: String {
        noResultsSearchTerm == nil ? L10n.Plp.NoResults.message : L10n.Search.Screen.NoResultsView.message
    }

    public var isBrandListing: Bool {
        brand != nil
    }

    public var isWishlistEnabled: Bool {
        dependencies.configurationService.isFeatureEnabled(.wishlist)
    }

    public init(
        dependencies: ProductListingDependencyContainer,
        category: String? = nil,
        searchText: String? = nil,
        brand: BrandSuggestion? = nil,
        sort: String? = nil,
        urlQueryParameters: [String: String]? = nil,
        mode: ProductListingViewMode = .listing,
        skeletonItemsSize: Int = Constants.defaultSkeletonItemsSize,
        navigate: @escaping (ProductListingRoute) -> Void,
        searchNavigation: ProductListingSearchNavigation
    ) {
        self.dependencies = dependencies
        style = dependencies.plpStyleListProvider.style
        self.category = category
        self.brand = brand
        self.mode = mode
        sortOption = sort
        query = searchText ?? urlQueryParameters.map(\.values)?.joined(separator: ",")
        let initialState: ProductListingPager.State = .loadingFirstPage(
            .init(title: "", products: Product.skeletons(count: skeletonItemsSize))
        )
        state = initialState
        pager = .init(state: initialState)
        wishlistContent = []
        self.navigate = navigate
        self.searchNavigation = searchNavigation
    }

    public func viewDidAppear() {
        Task { @MainActor in
            wishlistContent = await dependencies.wishlistService.getWishlistContent()
        }
        Task {
            await load(.firstPage)
        }
        Task {
            await loadPriceBoundsIfNeeded()
        }
    }

    public func didDisplay(_ product: Product) {
        guard products.last?.id == product.id, !state.isLoadingNextPage else { return }

        Task {
            await load(.nextPage)
        }
    }

    public func setListStyle(_ style: ProductListingListStyle) {
        dependencies.plpStyleListProvider.set(style)
    }

    public func didSelect(_ product: Product) {
        navigate(.productDetails(.productDetails(.product(product))))
    }

    public func isFavoriteState(for product: Product) -> Bool {
        wishlistContent.contains { $0.product.id == product.id }
    }

    public func didTapSearch() {
        guard case .listing(let openSearch) = searchNavigation else { return }
        openSearch()
    }

    public func didTapBack() {
        guard case .searchResults(let goBack, _) = searchNavigation else { return }
        goBack()
    }

    public func didTapSearchBar() {
        guard case .searchResults(_, let editSearchTerm) = searchNavigation else { return }
        editSearchTerm()
    }

    public func didTapAddToWishlist(for product: Product, isFavorite: Bool) {
        Task { @MainActor in
            if !isFavorite {
                await dependencies.wishlistService.addProduct(SelectedProduct(product: product))
                dependencies.analytics.trackAddToWishlist(productID: product.id)
            } else {
                await dependencies.wishlistService.removeProduct(withId: product.id)
                dependencies.analytics.trackRemoveFromWishlist(productID: product.id)
            }
            wishlistContent = await dependencies.wishlistService.getWishlistContent()
        }
    }

    public func didApplyFilters(_ filters: ProductFilterInput?, sort: String?) {
        self.filters = filters
        sortOption = sort
        showRefine = false
        // A transient error describes the previous result set; leaving its Snackbar up over a
        // freshly filtered listing reads as the filter having failed.
        transientError = nil
        pager.resetResultSet()
        publish(pager.state)

        Task {
            await load(.firstPage)
        }
    }

    @MainActor
    public func refresh() async {
        await load(.refresh)
    }

    public func didDismissTransientError() {
        transientError = nil
    }

    @MainActor
    public func retryTransientError() async {
        guard let request = transientError?.request else { return }
        transientError = nil
        let isRefresh = request == .refresh
        if isRefresh { isRetryingRefresh = true }
        defer { if isRefresh { isRetryingRefresh = false } }
        await load(request.pageRequest)
    }

    @MainActor
    public func retry() async {
        await load(.firstPage)
    }

    // MARK: - Private

    /// Fetched once per screen. The bounds describe the whole collection: constant across
    /// pagination and unaffected by the active filters, mirroring web (ALFMOB-472). A failure
    /// is not surfaced — the Price row simply doesn't appear until the next `viewDidAppear`
    /// re-fetches it.
    @MainActor
    private func loadPriceBoundsIfNeeded() async {
        // Gated on "asked", not on "got a result": `viewDidAppear` fires again on every return
        // from a PDP, and a category with no filterable range legitimately yields nil — keying
        // off `priceBounds` would re-query it every time.
        guard !didRequestPriceBounds, mode == .listing, let collectionHandle = category else { return }
        didRequestPriceBounds = true

        do {
            let range = try await dependencies.productListingService.categoryPriceRange(
                collectionHandle: collectionHandle
            )
            priceBounds = range.flatMap(PriceFilterBounds.init(priceRange:))
        } catch {
            // Only the nil result must not be re-queried — it is a legitimate answer. A throw is
            // not, so release the latch: otherwise one transient failure hides the Price row for
            // the life of the screen, with no path back to it.
            didRequestPriceBounds = false
            dependencies.log.error("Error fetching category price range: \(error)")
        }
    }

    @MainActor
    private func load(_ request: ProductListingPageRequest) async {
        guard var ticket = pager.begin(request) else { return }
        transientError = nil
        publish(pager.state)

        while true {
            let result: Result<ProductListing, Error>
            do {
                result = .success(try await fetchPage(after: ticket.cursor))
            } catch {
                result = .failure(error)
            }

            guard let commit = pager.commit(result, for: ticket) else { return }
            if let continuation = commit.continuation {
                ticket = continuation
                continue
            }
            if case .failure(let error) = result, !(error is CancellationError) {
                dependencies.log.error("Error fetching product listing (\(request)): \(error)")
            }
            publish(pager.state)
            if let error = commit.transientError {
                transientError = error
            }
            return
        }
    }

    private func publish(_ newState: ProductListingPager.State) {
        guard state != newState else { return }
        state = newState
    }

    /// Routes a page request to the right operation for the screen's mode: category
    /// browsing hits `productList`, search results hit `searchProducts`.
    private func fetchPage(after: String?) async throws -> ProductListing {
        switch mode {
        case .listing:
            guard let collectionHandle = category else { throw MissingListingKey() }
            return try await dependencies.productListingService.productListPage(
                collectionHandle: collectionHandle,
                after: after,
                sort: sortOption,
                filters: filters
            )

        case .searchResults:
            guard let searchTerm = isBrandListing ? "" : query else { throw MissingListingKey() }
            return try await dependencies.productListingService.searchPage(
                searchTerm: searchTerm,
                after: after,
                sort: sortOption,
                filters: searchFilters
            )
        }
    }

    private var noResultsSearchTerm: String? {
        mode == .searchResults && !isBrandListing ? query : nil
    }

    private var searchFilters: ProductFilterInput? {
        guard let brand else { return filters }
        return (filters ?? .init()).pinned(toBrandKey: brand.key)
    }
}
