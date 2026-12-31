import Combine
import Foundation
import Model
import SwiftUI

public class MockProductListingViewModel: ProductListingViewModelProtocol {
    public var state: PaginatedViewState<ProductListingViewStateModel, ProductListingViewErrorType>
    public var transientError: ProductListingTransientError?
    public var isRetryingRefresh = false
    public var products: [Product]
    public var wishlistContent: [SelectedProduct]
    public var title: String = "Title"
    public var searchTerm: String?
    public var isNoResults = false
    public var noResultsTitle = ""
    public var noResultsMessage = ""
    public var isBrandListing = false
    public var totalNumberOfProducts: Int
    public var style: ProductListingListStyle = .grid
    public var sortOption: String?
    public var filters: ProductFilterInput?
    public var priceBounds: PriceFilterBounds?
    public var showSearchButton = false
    public var showRefine: Bool = false
    public var isWishlistEnabled: Bool = false

    public init(
        state: PaginatedViewState<ProductListingViewStateModel, ProductListingViewErrorType>,
        products: [Product] = [],
        wishlistContent: [SelectedProduct] = []
    ) {
        self.state = state
        self.products = products
        self.wishlistContent = wishlistContent
        totalNumberOfProducts = products.count
    }

    public var onViewDidAppearCalled: (() -> Void)?
    public func viewDidAppear() {
        onViewDidAppearCalled?()
    }

    public var onDidSelectCalled: ((Product) -> Void)?
    public func didSelect(_ product: Product) {
        onDidSelectCalled?(product)
    }

    public var onDidDisplayCalled: ((Product) -> Void)?
    public func didDisplay(_ product: Product) {
        onDidDisplayCalled?(product)
    }

    public var onIsFavoriteStateCalled: ((Product) -> Bool)?
    public func isFavoriteState(for product: Product) -> Bool {
        onIsFavoriteStateCalled?(product) ?? false
    }

    public var didTapSearchCalled: (() -> Void)?
    public func didTapSearch() {
        didTapSearchCalled?()
    }

    public var onDidTapBackCalled: (() -> Void)?
    public func didTapBack() {
        onDidTapBackCalled?()
    }

    public var onDidTapSearchBarCalled: (() -> Void)?
    public func didTapSearchBar() {
        onDidTapSearchBarCalled?()
    }

    public var onSetListStyleCalled: ((ProductListingListStyle) -> Void)?
    public func setListStyle(_ style: ProductListingListStyle) {
        onSetListStyleCalled?(style)
    }

    public var onDidTapAddToWishlistCalled: ((Product, Bool) -> Void)?
    public func didTapAddToWishlist(for product: Product, isFavorite: Bool) {
        onDidTapAddToWishlistCalled?(product, isFavorite)
    }

    public var onDidApplyFiltersCalled: ((ProductFilterInput?, String?) -> Void)?
    public func didApplyFilters(_ filters: ProductFilterInput?, sort: String?) {
        onDidApplyFiltersCalled?(filters, sort)
    }

    public var onRefreshCalled: (() -> Void)?
    public func refresh() async {
        onRefreshCalled?()
    }

    public var onDidDismissTransientErrorCalled: (() -> Void)?
    public func didDismissTransientError() {
        onDidDismissTransientErrorCalled?()
    }

    public var onRetryTransientErrorCalled: (() -> Void)?
    public func retryTransientError() async {
        onRetryTransientErrorCalled?()
    }

    public var onRetryCalled: (() -> Void)?
    public func retry() async {
        onRetryCalled?()
    }
}
