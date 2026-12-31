import Mocks
import Model
import SharedUI
import SnapshotTesting
import SwiftUI
import TestUtils
import XCTest
@testable import ProductListing

/// Deliberately no image URLs anywhere in this suite, matching the Product Details one. Any real URL
/// puts `RemoteImage` in a race between its empty and failure branches, which paint very different
/// colours over most of every card, and `defaultImage()` compares at full precision. The fixture's
/// default variant carries no colour and so no media, leaving the card's reserved image slot —
/// deterministic, and the grid geometry these tests exist to cover is unaffected.
final class ProductListingViewSnapshotTests: XCTestCase {
    private let isRecording = false

    /// Names vary in length on purpose: a one-line name and a wrapping two-line name in the same
    /// row are what make a card-alignment regression visible.
    private func makeProducts(_ count: Int) -> [Product] {
        let names = [
            "Structured Leather Crossbody Bag",
            "Capucines BB",
            "Low Key Hobo",
            "Neverful MM",
        ]
        return (0..<count).map { index in
            .fixture(
                id: "\(index)",
                name: names[index % names.count],
                brand: .fixture(name: "Mindera Test Store")
            )
        }
    }

    private func makeViewModel(
        products: [Product],
        state: PaginatedViewState<ProductListingViewStateModel, ProductListingViewErrorType>? = nil
    ) -> MockProductListingViewModel {
        let viewModel = MockProductListingViewModel(
            state: state ?? .success(.init(title: "Bags", products: products)),
            products: products
        )
        viewModel.title = "Bags"
        return viewModel
    }

    /// The default two-per-row grid, and the info bar's item count above it.
    func test_productListingView_gridStyle() {
        let viewModel = makeViewModel(products: makeProducts(4))
        viewModel.style = .grid
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    /// The one-per-row arrangement, where the card switches to its large size.
    func test_productListingView_listStyle() {
        let viewModel = makeViewModel(products: makeProducts(3))
        viewModel.style = .list
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    /// First-page load: the cards render as skeletons and the info bar hides its count.
    func test_productListingView_loadingFirstPage() {
        let products = makeProducts(4)
        let viewModel = makeViewModel(
            products: products,
            state: .loadingFirstPage(.init(title: "Bags", products: products))
        )
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    /// Pagination: the grid stays put and a loader is appended beneath it.
    func test_productListingView_loadingNextPage() {
        let products = makeProducts(4)
        let viewModel = makeViewModel(
            products: products,
            state: .loadingNextPage(.init(title: "Bags", products: products))
        )
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    /// The error overlay sits on top of an intentionally empty scroll view, so pull-to-refresh and
    /// the Retry button both survive the failure.
    func test_product_listing_view_with_generic_error() {
        let viewModel = makeViewModel(products: [], state: .error(.generic))
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    func test_product_listing_view_with_server_error() {
        let viewModel = makeViewModel(products: [], state: .error(.serverError))
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    func test_product_listing_view_with_rate_limited_error() {
        let viewModel = makeViewModel(products: [], state: .error(.rateLimited))
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    func test_product_listing_view_with_no_connection_error() {
        let viewModel = makeViewModel(products: [], state: .error(.noConnection))
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    func test_no_results_shows_title_and_message_under_the_filter_bar_without_retry() {
        let viewModel = makeViewModel(products: [])
        viewModel.isNoResults = true
        viewModel.noResultsTitle = L10n.Search.Screen.NoResultsView.term("zzz")
        viewModel.noResultsMessage = L10n.Search.Screen.NoResultsView.message
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    func test_search_results_header_shows_back_chevron_and_search_term() {
        let viewModel = makeViewModel(products: makeProducts(4))
        viewModel.searchTerm = "cream"
        let sut = NavigationStack { ProductListingView(viewModel: viewModel) }
        assertSnapshot(of: sut.embededInContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    func test_retrying_a_refresh_shows_a_loader_pinned_over_the_products() {
        let viewModel = makeViewModel(products: makeProducts(4))
        viewModel.isRetryingRefresh = true
        let sut = ProductListingView(viewModel: viewModel)
        assertSnapshot(of: sut.embededInFullHeightContainer(),
                       as: .defaultImage(),
                       record: isRecording)
    }

    func test_transient_error_snackbar_shows_a_retry_action_beside_close() {
        let sut = SnackbarView(
            configuration: .transientError(.init(request: .nextPage, error: .noConnection), onRetry: {}, onDismiss: {})
        )
        .padding(Sizing.spacingSpacingXs)
        assertSnapshot(of: sut.embededInContainer(height: 80),
                       as: .defaultImage(),
                       record: isRecording)
    }
}
