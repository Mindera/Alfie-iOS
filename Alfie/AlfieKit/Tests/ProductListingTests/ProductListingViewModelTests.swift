import Combine
import Mocks
import Model
import TestUtils
import XCTest
@testable import ProductListing

final class ProductListingViewModelTests: XCTestCase {
    private var sut: ProductListingViewModel!
    private var mockProductListing: MockProductListingService!
    private var mockWishlistService: MockWishlistService!
    private let log = MockLogger()

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockProductListing = MockProductListingService()
        mockWishlistService = MockWishlistService()
        sut = .init(
            dependencies: ProductListingDependencyContainer(
                productListingService: mockProductListing,
                plpStyleListProvider: ProductListingStyleProvider(userDefaults: MockUserDefaults()),
                wishlistService: mockWishlistService,
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                configurationService: MockConfigurationService(),
                log: log
            ),
            navigate: { _ in },
            searchNavigation: .listing(openSearch: {})
        )
    }

    override func tearDownWithError() throws {
        sut = nil
        mockProductListing = nil
        mockWishlistService = nil
        try super.tearDownWithError()
    }

    // MARK: - totalCount surfacing (AC 5)

    func test_totalNumberOfProducts_surfaces_latest_response_totalCount() {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(pagination: .fixture(totalCount: 42), products: Array(Product.fixtures.prefix(5)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertEqual(sut.totalNumberOfProducts, 42)
    }

    func test_totalNumberOfProducts_defaults_to_zero_before_first_response() {
        XCTAssertEqual(sut.totalNumberOfProducts, 0)
    }

    func test_totalNumberOfProducts_defaults_to_zero_when_totalCount_omitted() {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(pagination: .fixture(totalCount: nil), products: Array(Product.fixtures.prefix(5)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertEqual(sut.totalNumberOfProducts, 0)
    }

    // MARK: - Wishlist heart toggle

    func test_isFavoriteState_returnsTrue_whenProductIsInWishlist() {
        let productId = "product-1"
        let blueVariant = Product.Variant.fixture(colour: .fixture(id: "blue", name: "Blue"))
        let redVariant = Product.Variant.fixture(colour: .fixture(id: "red", name: "Red"))
        let product = Product.fixture(id: productId, defaultVariant: redVariant, variants: [blueVariant, redVariant])
        // Match by product id, regardless of which variant happens to be stored.
        let service = MockWishlistService(products: [SelectedProduct(product: product, selectedVariant: blueVariant)])
        sut = makeSUT(wishlistService: service)
        let viewModel = sut!

        // `wishlistContent` is hydrated asynchronously on appear.
        XCTAssertEmitsValue(from: viewModel.$wishlistContent, where: { !$0.isEmpty }, afterTrigger: { viewModel.viewDidAppear() })

        XCTAssertTrue(viewModel.isFavoriteState(for: product))
    }

    func test_didTapAddToWishlist_whenUntoggling_removesProductFromWishlist() {
        let productId = "product-1"
        let blueVariant = Product.Variant.fixture(colour: .fixture(id: "blue", name: "Blue"))
        let redVariant = Product.Variant.fixture(colour: .fixture(id: "red", name: "Red"))
        let product = Product.fixture(id: productId, defaultVariant: redVariant, variants: [blueVariant, redVariant])
        // Defensive: pre-load multiple entries to confirm every row sharing the product id is removed.
        let service = MockWishlistService(products: [
            SelectedProduct(product: product, selectedVariant: blueVariant),
            SelectedProduct(product: product, selectedVariant: redVariant)
        ])
        sut = makeSUT(wishlistService: service)
        let viewModel = sut!

        XCTAssertEmitsValue(
            from: viewModel.$wishlistContent,
            where: { $0.isEmpty },
            afterTrigger: { viewModel.didTapAddToWishlist(for: product, isFavorite: true) }
        )
    }

    func test_didTapAddToWishlist_whenUntoggling_doesNotAffectOtherProducts() {
        let otherProduct = Product.fixture(id: "other")
        let targetProduct = Product.fixture(id: "target")
        let service = MockWishlistService(products: [
            SelectedProduct(product: otherProduct),
            SelectedProduct(product: targetProduct)
        ])
        sut = makeSUT(wishlistService: service)
        let viewModel = sut!

        XCTAssertEmitsValue(
            from: viewModel.$wishlistContent,
            where: { $0.count == 1 },
            afterTrigger: { viewModel.didTapAddToWishlist(for: targetProduct, isFavorite: true) }
        )

        XCTAssertEqual(viewModel.wishlistContent.first?.product.id, "other")
    }

    private func makeSUT(
        category: String? = nil,
        searchText: String? = nil,
        brand: BrandSuggestion? = nil,
        sort: String? = nil,
        urlQueryParameters: [String: String]? = nil,
        mode: ProductListingViewMode = .listing,
        skeletonItemsSize: Int = ProductListingViewModel.Constants.defaultSkeletonItemsSize,
        wishlistService: WishlistServiceProtocol? = nil,
        searchNavigation: ProductListingSearchNavigation = .listing(openSearch: {})
    ) -> ProductListingViewModel {
        .init(
            dependencies: ProductListingDependencyContainer(
                productListingService: mockProductListing,
                plpStyleListProvider: ProductListingStyleProvider(userDefaults: MockUserDefaults()),
                wishlistService: wishlistService ?? mockWishlistService,
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                configurationService: MockConfigurationService(),
                log: log
            ),
            category: category,
            searchText: searchText,
            brand: brand,
            sort: sort,
            urlQueryParameters: urlQueryParameters,
            mode: mode,
            skeletonItemsSize: skeletonItemsSize,
            navigate: { _ in },
            searchNavigation: searchNavigation
        )
    }

    // MARK: - Search results header

    func test_search_mode_exposes_search_term() {
        sut = makeSUT(searchText: "cream", mode: .searchResults)

        XCTAssertEqual(sut.searchTerm, "cream")
    }

    func test_browse_mode_has_no_search_term() {
        sut = makeSUT(category: "clothing", urlQueryParameters: ["category": "women/clothing"], mode: .listing)

        XCTAssertNil(sut.searchTerm)
    }

    func test_did_tap_back_goes_back_to_search_screen() {
        var goBackCount = 0
        var editSearchTermCount = 0
        sut = makeSUT(
            searchText: "cream",
            mode: .searchResults,
            searchNavigation: .searchResults(
                goBack: { goBackCount += 1 },
                editSearchTerm: { editSearchTermCount += 1 }
            )
        )

        sut.didTapBack()

        XCTAssertEqual(goBackCount, 1)
        XCTAssertEqual(editSearchTermCount, 0)
    }

    func test_did_tap_search_bar_goes_back_to_search_screen_to_edit_search_term() {
        var goBackCount = 0
        var editSearchTermCount = 0
        sut = makeSUT(
            searchText: "cream",
            mode: .searchResults,
            searchNavigation: .searchResults(
                goBack: { goBackCount += 1 },
                editSearchTerm: { editSearchTermCount += 1 }
            )
        )

        sut.didTapSearchBar()

        XCTAssertEqual(editSearchTermCount, 1)
        XCTAssertEqual(goBackCount, 0)
    }

    func test_loading_first_page_shows_skeleton_items() {
        sut = .init(
            dependencies: ProductListingDependencyContainer(
                productListingService: mockProductListing,
                plpStyleListProvider: ProductListingStyleProvider(userDefaults: MockUserDefaults()),
                wishlistService: mockWishlistService,
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                configurationService: MockConfigurationService(),
                log: log
            ),
            category: "clothing",
            urlQueryParameters: ["category": "women/clothing"],
            skeletonItemsSize: 2,
            navigate: { _ in },
            searchNavigation: .listing(openSearch: {})
        )

        XCTAssertTrue(sut.state.isLoadingFirstPage)
        XCTAssertEqual(sut.state.value?.title, "")
        XCTAssertEqual(sut.state.value?.products.count, 2)
    }

    func test_fetch_first_page_with_filter_params_on_landing() {
        sut = .init(
            dependencies: ProductListingDependencyContainer(
                productListingService: mockProductListing,
                plpStyleListProvider: ProductListingStyleProvider(userDefaults: MockUserDefaults()),
                wishlistService: mockWishlistService,
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                configurationService: MockConfigurationService(),
                log: log
            ),
            category: "clothing",
            sort: "sort",
            urlQueryParameters: ["category": "women/clothing"],
            navigate: { _ in },
            searchNavigation: .listing(openSearch: {})
        )

        XCTAssertTrue(sut.state.isLoadingFirstPage)
        XCTAssertEqual(sut.title, "")

        mockProductListing.onProductListPageCalled = { collectionHandle, _, sort, _ in
            XCTAssertEqual(collectionHandle, "clothing")
            XCTAssertEqual(sort, "sort")
            return ProductListing.fixture(title: "Women's Clothing",
                                          pagination: .fixture(totalCount: 5),
                                          products: Array(Product.fixtures.prefix(5)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertEqual(sut.title, "Women's Clothing")
        XCTAssertEqual(sut.totalNumberOfProducts, 5)
    }

    func test_fetch_first_page_in_search_mode_calls_search() {
        sut = makeSUT(searchText: "something", sort: "sort", mode: .searchResults)

        XCTAssertTrue(sut.state.isLoadingFirstPage)
        XCTAssertEqual(sut.title, "")

        mockProductListing.onSearchPageCalled = { searchTerm, _, sort, _ in
            XCTAssertEqual(searchTerm, "something")
            XCTAssertEqual(sort, "sort")
            return ProductListing.fixture(title: "Results",
                                          pagination: .fixture(totalCount: 5),
                                          products: Array(Product.fixtures.prefix(5)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertEqual(sut.totalNumberOfProducts, 5)
    }

    // MARK: - Brand listing

    func test_brand_listing_searches_a_blank_term_pinned_to_the_brand_key_and_shows_the_brand_name() {
        sut = makeBrandListingSUT()
        let searches = recordSearches()

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(searches.all, [.init(searchTerm: "", after: nil, sort: nil, filters: .init(brandNames: ["acme-key"]))])
        XCTAssertEqual(sut.searchTerm, "Acme")
        XCTAssertTrue(sut.isBrandListing)
    }

    func test_brand_listing_applying_another_brand_keeps_only_the_pinned_key() {
        sut = makeBrandListingSUT()
        let searches = recordSearches()
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEmitsValue(
            from: sut.$state,
            where: \.isSuccess,
            afterTrigger: { self.sut.didApplyFilters(.init(brandNames: ["Other", "More"]), sort: nil) }
        )

        XCTAssertEqual(searches.all.last?.filters, .init(brandNames: ["acme-key"]))
    }

    func test_brand_listing_passes_sort_and_other_filters_through() {
        sut = makeBrandListingSUT()
        let searches = recordSearches()
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEmitsValue(
            from: sut.$state,
            where: \.isSuccess,
            afterTrigger: {
                self.sut.didApplyFilters(.init(maxPrice: 120, minPrice: 40, productTypes: ["Bags"]), sort: "PRICE_ASC")
            }
        )

        XCTAssertEqual(
            searches.all.last,
            .init(
                searchTerm: "",
                after: nil,
                sort: "PRICE_ASC",
                filters: .init(brandNames: ["acme-key"], maxPrice: 120, minPrice: 40, productTypes: ["Bags"])
            )
        )
    }

    func test_brand_listing_next_page_keeps_the_pinned_key() {
        sut = makeBrandListingSUT()
        let products = Array(Product.fixtures.prefix(2))
        let searches = recordSearches { after in
            .fixture(
                pagination: .fixture(endCursor: after == nil ? "cursor-1" : nil, hasNextPage: after == nil),
                products: after == nil ? products : [.fixture(id: "next-page")]
            )
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEmitsValue(
            from: sut.$state,
            where: \.isSuccess,
            afterTrigger: { self.sut.didDisplay(products[1]) }
        )

        XCTAssertEqual(
            searches.all.last,
            .init(searchTerm: "", after: "cursor-1", sort: nil, filters: .init(brandNames: ["acme-key"]))
        )
    }

    func test_search_results_for_a_search_term_are_not_a_brand_listing() {
        sut = makeSUT(searchText: "Acme", mode: .searchResults)

        XCTAssertFalse(sut.isBrandListing)
    }

    private func makeBrandListingSUT() -> ProductListingViewModel {
        makeSUT(
            brand: .fixture(key: "acme-key", name: "Acme"),
            mode: .searchResults,
            searchNavigation: .searchResults(goBack: {}, editSearchTerm: {})
        )
    }

    private func recordSearches(
        answer: @escaping (String?) -> ProductListing = { _ in .fixture(products: Array(Product.fixtures.prefix(2))) }
    ) -> SearchRecorder {
        let recorder = SearchRecorder()
        mockProductListing.onSearchPageCalled = { searchTerm, after, sort, filters in
            recorder.all.append(.init(searchTerm: searchTerm, after: after, sort: sort, filters: filters))
            return answer(after)
        }
        return recorder
    }

    func test_category_listing_without_a_category_fails_as_a_generic_load_failure() {
        sut = makeSUT(category: nil, mode: .listing)
        mockProductListing.onProductListPageCalled = { _, _, _, _ in .fixture(products: Array(Product.fixtures.prefix(2))) }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.state, .error(.generic))
        XCTAssertNil(sut.noResults)
    }

    func test_search_results_without_a_search_term_or_brand_fail_as_a_generic_load_failure() {
        sut = makeSUT(searchText: nil, brand: nil, mode: .searchResults)
        mockProductListing.onSearchPageCalled = { _, _, _, _ in .fixture(products: Array(Product.fixtures.prefix(2))) }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.state, .error(.generic))
        XCTAssertNil(sut.noResults)
    }

    func test_first_page_with_zero_products_and_no_next_page_shows_no_results_without_failing() {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            .fixture(title: "Clothing", pagination: .fixture(totalCount: 0, hasNextPage: false), products: [])
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertNotNil(sut.noResults)
        XCTAssertFalse(sut.state.didFail)
        XCTAssertEqual(sut.products.count, 0)
        XCTAssertEqual(sut.title, "Clothing")
        XCTAssertNil(sut.transientError)
    }

    func test_refresh_with_zero_products_replaces_loaded_products_with_no_results() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in .fixture(products: Array(Product.fixtures.prefix(3))) }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            .fixture(pagination: .fixture(totalCount: 0, hasNextPage: false), products: [])
        }

        await sut.refresh()

        XCTAssertNotNil(sut.noResults)
        XCTAssertFalse(sut.state.didFail)
        XCTAssertEqual(sut.products.count, 0)
        XCTAssertNil(sut.transientError)
    }

    func test_no_results_copy_for_search_results_quotes_the_search_term() {
        sut = makeSUT(searchText: "zzz", mode: .searchResults)
        stubNoProducts()

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.noResults?.title, "No results found for \"zzz\"")
        XCTAssertEqual(sut.noResults?.message, "Please check the spelling or try different words.")
    }

    func test_no_results_copy_for_search_results_keeps_the_search_term_under_a_refine_filter() {
        sut = makeSUT(searchText: "zzz", mode: .searchResults)
        stubNoProducts()

        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didApplyFilters(.init(minPrice: 40), sort: nil) }
        )

        XCTAssertEqual(sut.noResults?.title, "No results found for \"zzz\"")
        XCTAssertEqual(sut.noResults?.message, "Please check the spelling or try different words.")
    }

    func test_no_results_copy_for_a_category_is_no_products_found() {
        sut = makeSUT(category: "clothing")
        stubNoProducts()

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.noResults?.title, "No products found")
        XCTAssertEqual(sut.noResults?.message, "There are no products to show right now.")
    }

    func test_no_results_copy_for_a_brand_listing_is_no_products_found() {
        sut = makeSUT(brand: .fixture(key: "acme-key", name: "Acme"), mode: .searchResults)
        stubNoProducts()

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.noResults?.title, "No products found")
        XCTAssertEqual(sut.noResults?.message, "There are no products to show right now.")
    }

    private func stubNoProducts() {
        let noProducts = ProductListing.fixture(pagination: .fixture(totalCount: 0, hasNextPage: false), products: [])
        mockProductListing.onProductListPageCalled = { _, _, _, _ in noProducts }
        mockProductListing.onSearchPageCalled = { _, _, _, _ in noProducts }
    }

    // MARK: - Automatic next-page request (#358)

    func test_first_page_with_zero_products_and_a_next_page_fetches_the_next_page_with_its_cursor_showing_no_product_card() {
        sut = makeSUT(category: "clothing")
        let cursors = recordCategoryPages([
            .emptyWithNextPage(),
            .fixture(pagination: .fixture(hasNextPage: false), products: Array(Product.fixtures.prefix(2)))
        ])
        var statesShown: [ProductListingPager.State] = []
        let subscription = sut.$state.sink { statesShown.append($0) }

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { self.sut.viewDidAppear() })

        subscription.cancel()
        XCTAssertEqual(cursors.all, [nil, "cursor-1"])
        XCTAssertEqual(statesShown.map(\.isLoadingFirstPage), [true, false])
    }

    func test_automatic_next_page_request_ends_with_the_products_of_the_first_non_empty_page() {
        sut = makeSUT(category: "clothing")
        _ = recordCategoryPages([
            .emptyWithNextPage(title: "Empty"),
            .fixture(
                title: "Clothing",
                pagination: .fixture(totalCount: 7, endCursor: "cursor-2", hasNextPage: true),
                products: [.fixture(id: "first"), .fixture(id: "second")]
            )
        ])

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.products.map(\.id), ["first", "second"])
        XCTAssertEqual(sut.title, "Clothing")
        XCTAssertEqual(sut.totalNumberOfProducts, 7)
        XCTAssertNil(sut.noResults)
        XCTAssertNil(sut.transientError)
    }

    func test_automatic_next_page_request_ends_in_no_results_when_an_empty_page_has_no_next_page() {
        sut = makeSUT(category: "clothing")
        let cursors = recordCategoryPages([
            .emptyWithNextPage(),
            .fixture(pagination: .fixture(totalCount: 0, hasNextPage: false), products: [])
        ])

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertNotNil(sut.noResults)
        XCTAssertFalse(sut.state.didFail)
        XCTAssertEqual(sut.products.count, 0)
        XCTAssertNil(sut.transientError)
        XCTAssertEqual(cursors.all, [nil, "cursor-1"])
    }

    func test_automatic_next_page_request_repeats_over_several_empty_pages_in_a_row() {
        sut = makeSUT(category: "clothing")
        let cursors = recordCategoryPages([
            .emptyWithNextPage(),
            .emptyWithNextPage(endCursor: "cursor-2"),
            .emptyWithNextPage(endCursor: "cursor-3"),
            .emptyWithNextPage(endCursor: "cursor-4"),
            .fixture(pagination: .fixture(hasNextPage: false), products: [.fixture(id: "found")])
        ])

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(cursors.all, [nil, "cursor-1", "cursor-2", "cursor-3", "cursor-4"])
        XCTAssertEqual(sut.products.map(\.id), ["found"])
    }

    func test_automatic_next_page_request_ends_in_no_results_when_the_cursor_does_not_advance() {
        sut = makeSUT(category: "clothing")
        let cursors = recordCategoryPages([
            .emptyWithNextPage(endCursor: "cursor-1"),
            .emptyWithNextPage(endCursor: "cursor-1")
        ])

        XCTAssertEmitsValue(from: sut.$state, where: { !$0.isLoadingFirstPage }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(cursors.all, [nil, "cursor-1"])
        XCTAssertNotNil(sut.noResults)
        XCTAssertFalse(sut.state.didFail)
    }

    func test_automatic_next_page_request_ends_in_no_results_when_an_empty_page_has_no_cursor() {
        sut = makeSUT(category: "clothing")
        let cursors = recordCategoryPages([.emptyWithNextPage(endCursor: nil)])

        XCTAssertEmitsValue(from: sut.$state, where: { !$0.isLoadingFirstPage }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(cursors.all, [nil])
        XCTAssertNotNil(sut.noResults)
        XCTAssertFalse(sut.state.didFail)
    }

    func test_refresh_from_no_results_fetches_the_first_page_again() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            .fixture(pagination: .fixture(totalCount: 0, endCursor: "old-cursor", hasNextPage: false), products: [])
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        let cursors = recordCategoryPages([.fixture(pagination: .fixture(hasNextPage: false), products: [.fixture(id: "fresh")])])

        await sut.refresh()

        XCTAssertEqual(cursors.all, [nil])
        XCTAssertEqual(sut.products.map(\.id), ["fresh"])
    }

    func test_refresh_automatic_next_page_request_replaces_loaded_products_with_no_results_when_an_empty_page_has_no_next_page() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            .fixture(products: [.fixture(id: "loaded-1"), .fixture(id: "loaded-2")])
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        let cursors = recordCategoryPages([
            .emptyWithNextPage(),
            .fixture(pagination: .fixture(totalCount: 0, hasNextPage: false), products: [])
        ])

        await sut.refresh()

        XCTAssertEqual(cursors.all, [nil, "cursor-1"])
        XCTAssertNotNil(sut.noResults)
        XCTAssertEqual(sut.products.count, 0)
        XCTAssertNil(sut.transientError)
    }

    func test_cancellation_during_a_first_page_automatic_next_page_request_is_a_generic_blocking_error() {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            guard after == nil else { throw CancellationError() }
            return .emptyWithNextPage()
        }

        XCTAssertEmitsValue(from: sut.$state, where: { $0.didFail }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.state, .error(.generic))
        XCTAssertNil(sut.noResults)
        XCTAssertNil(sut.transientError)
    }

    func test_search_results_first_page_with_zero_products_and_a_next_page_searches_the_next_page_with_its_cursor() {
        sut = makeSUT(searchText: "shoes", mode: .searchResults)
        let searches = recordSearches { after in
            after == nil
                ? .emptyWithNextPage()
                : .fixture(pagination: .fixture(hasNextPage: false), products: [.fixture(id: "found")])
        }

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(searches.all.map(\.after), [nil, "cursor-1"])
        XCTAssertEqual(searches.all.map(\.searchTerm), ["shoes", "shoes"])
        XCTAssertEqual(sut.products.map(\.id), ["found"])
    }

    func test_failure_during_a_first_page_automatic_next_page_request_is_a_blocking_error() {
        sut = makeSUT(category: "clothing")
        stubAnEmptyPageWithNextPageThenAServerError()

        XCTAssertEmitsValue(from: sut.$state, where: { $0.didFail }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.state, .error(.serverError))
        XCTAssertNil(sut.noResults)
        XCTAssertNil(sut.transientError)
    }

    func test_failure_during_a_refresh_automatic_next_page_request_keeps_loaded_products_with_a_refresh_transient_error() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            .fixture(
                pagination: .fixture(totalCount: 7, endCursor: "loaded-cursor", hasNextPage: true),
                products: [.fixture(id: "loaded-1"), .fixture(id: "loaded-2")]
            )
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        stubAnEmptyPageWithNextPageThenAServerError()

        await sut.refresh()

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertEqual(sut.products.map(\.id), ["loaded-1", "loaded-2"])
        XCTAssertEqual(sut.transientError, .init(request: .refresh, error: .serverError))
        XCTAssertEqual(sut.totalNumberOfProducts, 7)
    }

    func test_next_page_after_a_failed_refresh_automatic_next_page_request_is_fetched_from_the_loaded_products_cursor() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            .fixture(
                pagination: .fixture(totalCount: 7, endCursor: "loaded-cursor", hasNextPage: true),
                products: [.fixture(id: "loaded-1"), .fixture(id: "loaded-2")]
            )
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        stubAnEmptyPageWithNextPageThenAServerError()
        await sut.refresh()
        let cursors = recordCategoryPages([.fixture(pagination: .fixture(hasNextPage: false), products: [.fixture(id: "next")])])

        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )

        XCTAssertEqual(cursors.all, ["loaded-cursor"])
        XCTAssertEqual(sut.products.map(\.id), ["loaded-1", "loaded-2", "next"])
    }

    func test_failure_during_a_refresh_automatic_next_page_request_from_no_results_is_a_blocking_error() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            .fixture(pagination: .fixture(totalCount: 0, hasNextPage: false), products: [])
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        stubAnEmptyPageWithNextPageThenAServerError()

        await sut.refresh()

        XCTAssertEqual(sut.state, .error(.serverError))
        XCTAssertNil(sut.noResults)
        XCTAssertNil(sut.transientError)
    }

    func test_refresh_automatic_next_page_request_keeps_loaded_products_on_screen_until_products_arrive() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            .fixture(products: [.fixture(id: "loaded-1"), .fixture(id: "loaded-2")])
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        let cursors = recordCategoryPages([
            .emptyWithNextPage(),
            .fixture(pagination: .fixture(hasNextPage: false), products: [.fixture(id: "fresh")])
        ])
        var productsShown: [[String]] = []
        let subscription = sut.$state.sink { productsShown.append($0.value?.products.map(\.id) ?? []) }

        await sut.refresh()

        subscription.cancel()
        XCTAssertEqual(cursors.all, [nil, "cursor-1"])
        XCTAssertEqual(productsShown, [["loaded-1", "loaded-2"], ["fresh"]])
        XCTAssertNil(sut.transientError)
    }

    func test_page_of_an_automatic_next_page_request_landing_after_a_filter_change_is_dropped() async {
        // User story 18 (#358): the page the old chain was waiting on must not land over the filtered listing.
        sut = makeSUT(category: "clothing")
        let gate = FetchGate()
        let chainInFlight = expectation(description: "automatic next page in flight")
        let stalePageReturned = expectation(description: "stale page returned")
        var unfilteredCursors: [String?] = []
        mockProductListing.onProductListPageCalled = { _, after, _, filters in
            guard filters == nil else {
                return .fixture(pagination: .fixture(hasNextPage: false), products: [.fixture(id: "filtered")])
            }
            unfilteredCursors.append(after)
            guard after != nil else {
                return .emptyWithNextPage()
            }
            await gate.recordAndMaybeWait(signal: chainInFlight)
            stalePageReturned.fulfill()
            return .fixture(pagination: .fixture(hasNextPage: false), products: [.fixture(id: "stale")])
        }
        sut.viewDidAppear()
        await fulfillment(of: [chainInFlight], timeout: 1)
        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didApplyFilters(.init(minPrice: 40), sort: nil) }
        )
        let stalePageShown = expectation(description: "the stale page must not be shown")
        stalePageShown.isInverted = true
        let subscription = sut.$state.sink { state in
            if state.value?.products.contains(where: { $0.id == "stale" }) == true { stalePageShown.fulfill() }
        }

        await gate.open()

        await fulfillment(of: [stalePageReturned], timeout: 1)
        await fulfillment(of: [stalePageShown], timeout: 0.5)
        subscription.cancel()
        XCTAssertEqual(unfilteredCursors, [nil, "cursor-1"])
        XCTAssertEqual(sut.products.map(\.id), ["filtered"])
        XCTAssertEqual(sut.filters?.minPrice, 40)
    }

    private func stubAnEmptyPageWithNextPageThenAServerError() {
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            guard after == nil else { throw BFFRequestError(type: .serverError(status: 503)) }
            return .emptyWithNextPage(totalCount: 99)
        }
    }

    private func recordCategoryPages(_ pages: [ProductListing]) -> CursorRecorder {
        let recorder = CursorRecorder()
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            recorder.all.append(after)
            guard recorder.all.count <= pages.count else { throw BFFRequestError(type: .generic) }
            return pages[recorder.all.count - 1]
        }
        return recorder
    }

    func test_fetch_first_page_rate_limited_returns_rate_limited_state() {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .rateLimited(retryAfter: 5))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertTrue(sut.state.didFail)
        XCTAssertEqual(sut.state.failure, .rateLimited)
    }

    func test_fetch_first_page_server_error_returns_server_error_state() {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertTrue(sut.state.didFail)
        XCTAssertEqual(sut.state.failure, .serverError)
    }

    func test_fetch_next_page_with_filter_params_when_displays_last_item() {
        sut = .init(
            dependencies: ProductListingDependencyContainer(
                productListingService: mockProductListing,
                plpStyleListProvider: ProductListingStyleProvider(userDefaults: MockUserDefaults()),
                wishlistService: mockWishlistService,
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                configurationService: MockConfigurationService(),
                log: log
            ),
            category: "clothing",
            sort: "sort",
            urlQueryParameters: ["category": "women/clothing"],
            navigate: { _ in },
            searchNavigation: .listing(openSearch: {})
        )

        // First call (after == nil) returns a page with hasNextPage=true + cursor.
        // Second call (after == "cursor-1") proves the VM forwarded the stored cursor and
        // also propagated collectionHandle/sort across the second request.
        mockProductListing.onProductListPageCalled = { collectionHandle, after, sort, _ in
            if after == nil {
                return ProductListing.fixture(
                    pagination: .fixture(endCursor: "cursor-1", hasNextPage: true),
                    products: Product.fixtures
                )
            }
            XCTAssertEqual(after, "cursor-1")
            XCTAssertEqual(collectionHandle, "clothing")
            XCTAssertEqual(sort, "sort")
            return ProductListing.fixture(products: Product.fixtures)
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertTrue(sut.state.isSuccess)

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.didDisplay(Product.fixtures.last!) })

        XCTAssertTrue(sut.state.isLoadingNextPage)
    }

    func test_does_not_fetch_next_page_when_no_next_page() {
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Product.fixtures)
        }

        XCTAssertNoEmit(from: sut.$state, afterTrigger: { self.sut.didDisplay(Product.fixtures.last!) })
    }

    func test_does_not_fetch_next_page_while_displaying_products() {
        guard let penultimateProduct = Product.fixtures[safe: Product.fixtures.count - 2] else {
            return
        }
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Product.fixtures)
        }

        XCTAssertNoEmit(from: sut.$state, afterTrigger: { self.sut.didDisplay(penultimateProduct) })
    }

    func test_allows_showing_search_if_not_loading_and_not_showing_search_results() {
        sut = .init(
            dependencies: ProductListingDependencyContainer(
                productListingService: mockProductListing,
                plpStyleListProvider: ProductListingStyleProvider(userDefaults: MockUserDefaults()),
                wishlistService: mockWishlistService,
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                configurationService: MockConfigurationService(),
                log: log
            ),
            category: "clothing",
            sort: "sort",
            mode: .listing,
            navigate: { _ in },
            searchNavigation: .listing(openSearch: {})
        )

        mockProductListing.onProductListPageCalled = { collectionHandle, _, sort, _ in
            XCTAssertEqual(collectionHandle, "clothing")
            XCTAssertEqual(sort, "sort")
            return ProductListing.fixture(title: "Women's Clothing",
                                          pagination: .fixture(totalCount: 5),
                                          products: Array(Product.fixtures.prefix(5)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertTrue(sut.showSearchButton)
    }

    func test_does_not_allow_showing_search_if_loading() {
        sut = .init(
            dependencies: ProductListingDependencyContainer(
                productListingService: mockProductListing,
                plpStyleListProvider: ProductListingStyleProvider(userDefaults: MockUserDefaults()),
                wishlistService: mockWishlistService,
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                configurationService: MockConfigurationService(),
                log: log
            ),
            category: "clothing",
            urlQueryParameters: ["category": "women/clothing"],
            mode: .listing,
            skeletonItemsSize: 2,
            navigate: { _ in },
            searchNavigation: .listing(openSearch: {})
        )

        XCTAssertTrue(sut.state.isLoadingFirstPage)
        XCTAssertFalse(sut.showSearchButton)
    }

    func test_does_not_allow_showing_search_if_showing_search_results() {
        sut = .init(
            dependencies: ProductListingDependencyContainer(
                productListingService: mockProductListing,
                plpStyleListProvider: ProductListingStyleProvider(userDefaults: MockUserDefaults()),
                wishlistService: mockWishlistService,
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                configurationService: MockConfigurationService(),
                log: log
            ),
            searchText: "something",
            sort: "sort",
            mode: .searchResults,
            navigate: { _ in },
            searchNavigation: .searchResults(goBack: {}, editSearchTerm: {})
        )

        mockProductListing.onSearchPageCalled = { searchTerm, _, sort, _ in
            XCTAssertEqual(searchTerm, "something")
            XCTAssertEqual(sort, "sort")
            return ProductListing.fixture(title: "Results",
                                          pagination: .fixture(totalCount: 5),
                                          products: Array(Product.fixtures.prefix(5)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertFalse(sut.showSearchButton)
    }

    // MARK: - Pull-to-refresh (ALFMOB-470)

    func test_refresh_refetches_first_page_preserving_sort_and_filters() async {
        sut = makeSUT(category: "clothing", sort: "sort")
        let filters = ProductFilterInput(brandNames: ["Acme"])
        sut.filters = filters

        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(title: "Clothing", products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertTrue(sut.state.isSuccess)

        // Refresh must hit page 1 (after == nil) while forwarding the active sort + filters, and
        // replace the loaded products with the fresh response.
        var refreshedAfter: String? = "unset"
        var refreshedSort: String?
        var refreshedFilters: ProductFilterInput?
        mockProductListing.onProductListPageCalled = { _, after, sort, pageFilters in
            refreshedAfter = after
            refreshedSort = sort
            refreshedFilters = pageFilters
            return ProductListing.fixture(title: "Clothing", products: Array(Product.fixtures.suffix(2)))
        }

        await sut.refresh()

        XCTAssertNil(refreshedAfter)
        XCTAssertEqual(refreshedSort, "sort")
        XCTAssertEqual(refreshedFilters, filters)
        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertEqual(sut.products.count, 2)
        XCTAssertNil(sut.transientError)
    }

    func test_refresh_failure_keeps_loaded_products_and_emits_transient_error() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertTrue(sut.state.isSuccess)
        let seeded = sut.products.map(\.id)

        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }
        await sut.refresh()

        // Non-destructive: the loaded products stay on screen (still `.success`) and the failure
        // surfaces as a transient error, never a blocking error.
        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertEqual(sut.products.map(\.id), seeded)
        XCTAssertEqual(sut.transientError, .init(request: .refresh, error: .serverError))
    }

    func test_refresh_cancellation_keeps_loaded_products_and_emits_no_error() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertTrue(sut.state.isSuccess)
        let seeded = sut.products.map(\.id)

        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw CancellationError()
        }
        await sut.refresh()

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertEqual(sut.products.map(\.id), seeded)
        XCTAssertNil(sut.transientError)
    }

    func test_load_more_appends_next_page_and_stops_when_no_next_page() {
        sut = makeSUT(category: "clothing")
        let page1 = Array(Product.fixtures.prefix(3))
        let page2 = Array(Product.fixtures.suffix(3))
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            if after == nil {
                return ProductListing.fixture(
                    pagination: .fixture(endCursor: "cursor-1", hasNextPage: true),
                    products: page1
                )
            }
            return ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: page2)
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertEqual(sut.products.count, page1.count)

        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )
        XCTAssertEqual(sut.products.count, page1.count + page2.count)

        // hasNextPage is now false, so displaying the last item must not fetch again.
        XCTAssertNoEmit(from: sut.$state, afterTrigger: { self.sut.didDisplay(self.sut.products.last!) })
    }

    func test_failed_next_page_keeps_loaded_products_and_emits_transient_error() {
        sut = makeSUT(category: "clothing")
        let page1 = Array(Product.fixtures.prefix(3))
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            guard after == nil else { throw BFFRequestError(type: .noInternet) }
            return ProductListing.fixture(pagination: .fixture(endCursor: "cursor-1", hasNextPage: true), products: page1)
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEmitsValue(
            from: sut.$transientError,
            where: { $0 != nil },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertEqual(sut.products.map(\.id), page1.map(\.id))
        XCTAssertEqual(sut.transientError, .init(request: .nextPage, error: .noConnection))
    }

    func test_cancelled_next_page_keeps_loaded_products_and_emits_no_error() {
        sut = makeSUT(category: "clothing")
        let page1 = Array(Product.fixtures.prefix(3))
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            guard after == nil else { throw CancellationError() }
            return ProductListing.fixture(pagination: .fixture(endCursor: "cursor-1", hasNextPage: true), products: page1)
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )

        XCTAssertEqual(sut.products.map(\.id), page1.map(\.id))
        XCTAssertNil(sut.transientError)
    }

    func test_cancelled_first_page_raises_a_blocking_error() {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw CancellationError()
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.state.failure, .generic)
        XCTAssertNil(sut.transientError)
    }

    func test_refresh_after_paging_resets_to_first_page() async {
        sut = makeSUT(category: "clothing")
        let page1 = Array(Product.fixtures.prefix(3))
        let page2 = Array(Product.fixtures.suffix(3))
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            if after == nil {
                return ProductListing.fixture(
                    pagination: .fixture(endCursor: "cursor-1", hasNextPage: true),
                    products: page1
                )
            }
            return ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: page2)
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )
        XCTAssertEqual(sut.products.count, page1.count + page2.count)

        let refreshed = Array(Product.fixtures.prefix(2))
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: refreshed)
        }
        await sut.refresh()

        XCTAssertEqual(sut.products.count, refreshed.count)
    }

    func test_filtered_pagination_forwards_filters_on_every_page_and_refresh() async {
        sut = makeSUT(category: "clothing")
        let filters = ProductFilterInput(brandNames: ["Acme"])
        sut.filters = filters

        var forwardedFilters: [ProductFilterInput?] = []
        let page1 = Array(Product.fixtures.prefix(3))
        let page2 = Array(Product.fixtures.suffix(3))
        mockProductListing.onProductListPageCalled = { _, after, _, pageFilters in
            forwardedFilters.append(pageFilters)
            if after == nil {
                return ProductListing.fixture(
                    pagination: .fixture(endCursor: "cursor-1", hasNextPage: true),
                    products: page1
                )
            }
            return ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: page2)
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )
        await sut.refresh()

        // The dormant `ProductFilterInput` is forwarded identically on page 1, load-more, and refresh.
        XCTAssertEqual(forwardedFilters.count, 3)
        XCTAssertTrue(forwardedFilters.allSatisfy { $0 == filters })
    }

    func test_second_refresh_is_dropped_while_a_refresh_is_in_flight() async {
        sut = makeSUT(category: "clothing")

        // Seed a successful first page.
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertTrue(sut.state.isSuccess)

        // Hold the first refresh's fetch open so `isFetching` stays true while a second refresh runs.
        let gate = FetchGate()
        let firstFetchInFlight = expectation(description: "first refresh fetch is in-flight")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            await gate.recordAndMaybeWait(signal: firstFetchInFlight)
            return ProductListing.fixture(products: Array(Product.fixtures.suffix(2)))
        }

        async let firstRefresh: Void = sut.refresh()
        await fulfillment(of: [firstFetchInFlight], timeout: 1)

        // Second refresh while the first is in-flight must bail on the guard (no second fetch).
        await sut.refresh()
        let fetchesWhileInFlight = await gate.entries
        XCTAssertEqual(fetchesWhileInFlight, 1)

        await gate.open()
        await firstRefresh
        let totalFetches = await gate.entries
        XCTAssertEqual(totalFetches, 1)
        XCTAssertTrue(sut.state.isSuccess)
    }

    func test_load_more_is_dropped_while_a_refresh_is_in_flight() async {
        sut = makeSUT(category: "clothing")

        // Seed page 1 with a next page so displaying the last item would normally trigger a load-more.
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(
                pagination: .fixture(endCursor: "cursor-1", hasNextPage: true),
                products: Array(Product.fixtures.prefix(3))
            )
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertTrue(sut.state.isSuccess)

        // Hold a refresh open, then attempt a load-more via `didDisplay` — the `isFetching` guard on
        // `loadMoreProducts` must drop it, so no second fetch runs.
        let gate = FetchGate()
        let refreshInFlight = expectation(description: "refresh fetch is in-flight")
        let loadMoreFetched = expectation(description: "load-more must not fetch during refresh")
        loadMoreFetched.isInverted = true
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            await gate.recordAndMaybeWait(signal: refreshInFlight, secondSignal: loadMoreFetched)
            return ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: Array(Product.fixtures.suffix(2)))
        }

        async let refreshing: Void = sut.refresh()
        await fulfillment(of: [refreshInFlight], timeout: 1)

        sut.didDisplay(sut.products.last!)
        await fulfillment(of: [loadMoreFetched], timeout: 0.5)

        await gate.open()
        await refreshing
        let totalFetches = await gate.entries
        XCTAssertEqual(totalFetches, 1)
    }

    func test_reappearing_while_a_next_page_is_in_flight_does_not_refetch_page_one() async {
        sut = makeSUT(category: "clothing")
        let page1 = Array(Product.fixtures.prefix(3))
        let page2 = Array(Product.fixtures.suffix(2))
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(pagination: .fixture(endCursor: "cursor-1", hasNextPage: true), products: page1)
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        let gate = FetchGate()
        let nextPageInFlight = expectation(description: "next page fetch is in-flight")
        let pageOneFetched = expectation(description: "page 1 must not be fetched during a next page")
        pageOneFetched.isInverted = true
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            await gate.recordAndMaybeWait(signal: nextPageInFlight, secondSignal: pageOneFetched)
            return ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: page2)
        }

        sut.didDisplay(sut.products.last!)
        await fulfillment(of: [nextPageInFlight], timeout: 1)
        sut.viewDidAppear()
        await fulfillment(of: [pageOneFetched], timeout: 0.5)

        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { Task { await gate.open() } })
        XCTAssertEqual(sut.products.map(\.id), (page1 + page2).map(\.id))
    }

    // MARK: - Retry (error-state recovery)

    func test_retry_refetches_first_page_from_error_state() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertTrue(sut.state.didFail)

        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            XCTAssertNil(after)
            return ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }
        await sut.retry()

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertEqual(sut.products.count, 3)
    }

    func test_retry_stays_in_error_when_service_fails_again() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertTrue(sut.state.didFail)

        await sut.retry()

        XCTAssertTrue(sut.state.didFail)
        XCTAssertEqual(sut.state.failure, .serverError)
    }

    func test_refresh_is_dropped_while_a_retry_is_in_flight() async {
        sut = makeSUT(category: "clothing")

        // Drive into the error state.
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertTrue(sut.state.didFail)

        // Hold the retry's page-1 fetch open, then fire a pull-to-refresh — retry must hold `isFetching`
        // so refresh bails on its guard and no second fetch races.
        let gate = FetchGate()
        let retryInFlight = expectation(description: "retry fetch is in-flight")
        let refreshFetched = expectation(description: "refresh must not fetch during retry")
        refreshFetched.isInverted = true
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            await gate.recordAndMaybeWait(signal: retryInFlight, secondSignal: refreshFetched)
            return ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }

        async let retrying: Void = sut.retry()
        await fulfillment(of: [retryInFlight], timeout: 1)

        await sut.refresh()
        await fulfillment(of: [refreshFetched], timeout: 0.5)

        await gate.open()
        await retrying
        let totalFetches = await gate.entries
        XCTAssertEqual(totalFetches, 1)
        XCTAssertTrue(sut.state.isSuccess)
    }

    // MARK: - Retry (transient-error recovery)

    func test_retrying_a_failed_next_page_resends_it_with_the_same_cursor_and_clears_the_error() async {
        let recorder = loadFirstPageThenFailTheNextPageOnce()

        await sut.retryTransientError()

        XCTAssertEqual(recorder.cursors, [nil, "cursor-1", "cursor-1"])
        XCTAssertNil(recorder.errorWhenResent)
        XCTAssertNil(sut.transientError)
        XCTAssertEqual(sut.products.map(\.id), (recorder.page1 + recorder.page2).map(\.id))
    }

    func test_retrying_a_failed_refresh_resends_the_refresh_and_clears_the_error() async {
        sut = makeSUT(category: "clothing")
        let refreshed = Array(Product.fixtures.suffix(2))
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }
        await sut.refresh()
        var cursor: String?? = .none
        var errorWhenResent: ProductListingTransientError?
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            cursor = after
            errorWhenResent = self.sut.transientError
            return ProductListing.fixture(products: refreshed)
        }

        await sut.retryTransientError()

        XCTAssertEqual(cursor, .some(nil))
        XCTAssertNil(errorWhenResent)
        XCTAssertNil(sut.transientError)
        XCTAssertEqual(sut.products.map(\.id), refreshed.map(\.id))
    }

    func test_retrying_a_failed_refresh_shows_a_loader_until_it_lands() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }
        await sut.refresh()
        var isRetryingWhileInFlight = false
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            isRetryingWhileInFlight = self.sut.isRetryingRefresh
            return ProductListing.fixture(products: Array(Product.fixtures.suffix(2)))
        }

        await sut.retryTransientError()

        XCTAssertTrue(isRetryingWhileInFlight)
        XCTAssertFalse(sut.isRetryingRefresh)
    }

    func test_pulling_to_refresh_shows_no_retry_loader() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        var isRetryingWhileInFlight = true
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            isRetryingWhileInFlight = self.sut.isRetryingRefresh
            return ProductListing.fixture(products: Array(Product.fixtures.suffix(2)))
        }

        await sut.refresh()

        XCTAssertFalse(isRetryingWhileInFlight)
    }

    func test_retrying_a_failed_next_page_leaves_the_retry_loader_flag_unpublished() async {
        _ = loadFirstPageThenFailTheNextPageOnce()
        var publishes = 0
        let cancellable = sut.$isRetryingRefresh.dropFirst().sink { _ in publishes += 1 }

        await sut.retryTransientError()

        XCTAssertEqual(publishes, 0)
        cancellable.cancel()
    }

    func test_retrying_without_a_transient_error_sends_nothing() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(pagination: .fixture(endCursor: "cursor-1", hasNextPage: true), products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        var fetches = 0
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            fetches += 1
            return ProductListing.fixture(products: [])
        }

        await sut.retryTransientError()

        XCTAssertEqual(fetches, 0)
    }

    func test_scrolling_back_to_the_last_product_retries_a_failed_next_page_and_clears_the_error() {
        let recorder = loadFirstPageThenFailTheNextPageOnce()

        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )

        XCTAssertEqual(recorder.cursors, [nil, "cursor-1", "cursor-1"])
        XCTAssertNil(recorder.errorWhenResent)
        XCTAssertNil(sut.transientError)
        XCTAssertEqual(sut.products.map(\.id), (recorder.page1 + recorder.page2).map(\.id))
    }

    func test_a_next_page_clears_a_transient_error_left_by_a_refresh() async {
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(pagination: .fixture(endCursor: "cursor-1", hasNextPage: true), products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }
        await sut.refresh()
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: Array(Product.fixtures.suffix(2)))
        }

        XCTAssertEmitsValue(
            from: sut.$transientError,
            where: { $0 == nil },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )
    }

    private func loadFirstPageThenFailTheNextPageOnce() -> NextPageRecorder {
        sut = makeSUT(category: "clothing")
        let recorder = NextPageRecorder()
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            recorder.cursors.append(after)
            guard after != nil else {
                return ProductListing.fixture(
                    pagination: .fixture(endCursor: "cursor-1", hasNextPage: true),
                    products: recorder.page1
                )
            }
            guard recorder.cursors.count > 2 else { throw BFFRequestError(type: .noInternet) }
            recorder.errorWhenResent = self.sut.transientError
            return ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: recorder.page2)
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        XCTAssertEmitsValue(
            from: sut.$transientError,
            where: { $0 != nil },
            afterTrigger: { self.sut.didDisplay(self.sut.products.last!) }
        )
        return recorder
    }

    // MARK: - Filter lifetime (ALFMOB-487)

    func test_applying_filters_discards_the_cursor_and_refetches_page_one() {
        sut = makeSUT(category: "clothing")
        var requestedCursors: [String?] = []
        mockProductListing.onProductListPageCalled = { _, after, _, _ in
            requestedCursors.append(after)
            return ProductListing.fixture(
                pagination: .fixture(endCursor: "cursor-1", hasNextPage: true),
                products: Array(Product.fixtures.prefix(3))
            )
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        // A cursor from the unfiltered result set addresses a page that no longer exists once the
        // filter changes; carrying it over silently paginates into the previous query.
        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didApplyFilters(.init(minPrice: 40), sort: nil) }
        )

        XCTAssertEqual(requestedCursors, [nil, nil])
        XCTAssertEqual(sut.filters?.minPrice, 40)
    }

    func test_changing_sort_discards_the_cursor_and_preserves_filters() {
        sut = makeSUT(category: "clothing")
        var requestedCursors: [String?] = []
        var requestedSorts: [String?] = []
        var requestedFilters: [ProductFilterInput?] = []
        mockProductListing.onProductListPageCalled = { _, after, sort, filters in
            requestedCursors.append(after)
            requestedSorts.append(sort)
            requestedFilters.append(filters)
            return ProductListing.fixture(
                pagination: .fixture(endCursor: "cursor-1", hasNextPage: true),
                products: Array(Product.fixtures.prefix(3))
            )
        }
        let filters = ProductFilterInput(minPrice: 40)
        sut.filters = filters
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didApplyFilters(filters, sort: "LOW_TO_HIGH") }
        )

        XCTAssertEqual(requestedCursors, [nil, nil])
        XCTAssertEqual(requestedSorts.last, "LOW_TO_HIGH")
        XCTAssertEqual(requestedFilters.last, filters, "A sort change must not drop the active filters")
    }

    func test_a_new_category_starts_with_no_filters() {
        // Emergent from the navigation design — a different category is a different pushed screen
        // with its own view model — so this pins it as a guarantee rather than an accident.
        sut = makeSUT(category: "clothing")
        sut.filters = ProductFilterInput(minPrice: 40)

        let other = makeSUT(category: "shoes")

        XCTAssertNil(other.filters)
        XCTAssertNil(other.priceBounds)
    }

    // MARK: - Price bounds (ALFMOB-472 semantics)

    func test_price_bounds_are_fetched_once_on_screen_entry() {
        sut = makeSUT(category: "clothing")
        var boundsFetches = 0
        mockProductListing.onCategoryPriceRangeCalled = { handle in
            boundsFetches += 1
            XCTAssertEqual(handle, "clothing")
            return PriceRange(low: self.money(1_023), high: self.money(48_000))
        }
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }

        XCTAssertEmitsValue(from: sut.$priceBounds, where: { $0 != nil }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(sut.priceBounds?.minimum, 10, "1023 GBP minor units → £10")
        XCTAssertEqual(sut.priceBounds?.maximum, 480)
        XCTAssertEqual(boundsFetches, 1)
    }

    func test_a_failed_bounds_fetch_leaves_the_listing_alone() {
        // Bounds are auxiliary: losing them hides the Price row, it does not error the screen.
        sut = makeSUT(category: "clothing")
        mockProductListing.onCategoryPriceRangeCalled = { _ in
            throw BFFRequestError(type: .generic)
        }
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertTrue(sut.state.isSuccess)
        XCTAssertNil(sut.priceBounds)
    }

    func test_no_bounds_are_fetched_for_the_search_driven_listing() {
        // `categoryPriceRange` is keyed by collection handle, which a search has none of.
        sut = makeSUT(searchText: "shirt", mode: .searchResults)
        var boundsFetches = 0
        mockProductListing.onCategoryPriceRangeCalled = { _ in
            boundsFetches += 1
            return nil
        }
        mockProductListing.onSearchPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(boundsFetches, 0)
        XCTAssertNil(sut.priceBounds)
    }

    func test_a_category_without_bounds_is_not_requeried_on_every_appearance() {
        // `viewDidAppear` fires again on every return from a PDP. A category with no filterable
        // range yields nil legitimately, so the absence of a result must not look like "not asked".
        sut = makeSUT(category: "clothing")
        var boundsFetches = 0
        mockProductListing.onCategoryPriceRangeCalled = { _ in
            boundsFetches += 1
            return nil
        }
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }

        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })
        sut.viewDidAppear()
        sut.viewDidAppear()

        XCTAssertEqual(boundsFetches, 1)
        XCTAssertNil(sut.priceBounds)
    }

    func test_a_thrown_bounds_fetch_is_retried_on_the_next_appearance() {
        // The counterpart to the test above, and the distinction the latch has to make: a nil
        // result is a legitimate answer and must not be re-queried, but a throw is not an answer.
        // Latching on it would hide the Price row for the life of the screen with no path back.
        sut = makeSUT(category: "clothing")
        var boundsFetches = 0
        // The failure is deliberately silent, so the error log is the only signal that happens
        // *after* the latch is released. Waiting on the throw itself only proves the fetch was
        // attempted, and lets the second appearance reach the latch first and be swallowed.
        let firstFailureHandled = expectation(description: "first bounds failure handled")
        var loggedErrors: [String] = []
        log.onLogCalled = { level, message in
            guard level == .error else { return }
            loggedErrors.append(message)
            // Only the first `.error` releases the wait. The closure stays installed for the rest
            // of the test, and a second `fulfill()` is an XCTest API violation — an opaque failure of
            // exactly the kind this test was rewritten to avoid. A stray log is caught by name by
            // the `loggedErrors.count` assertion below instead.
            if loggedErrors.count == 1 { firstFailureHandled.fulfill() }
        }
        mockProductListing.onCategoryPriceRangeCalled = { _ in
            boundsFetches += 1
            guard boundsFetches > 1 else {
                throw BFFRequestError(type: .generic)
            }
            return PriceRange(low: self.money(1_023), high: self.money(48_000))
        }
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }

        sut.viewDidAppear()
        wait(for: [firstFailureHandled], timeout: 1)
        // Waiting on any `.error` keeps the wait off the log wording; pinning the wording here
        // instead means a reworded or unexpected log fails by name, quoting what was actually
        // logged, rather than as an opaque timeout on the retry below. Anchoring on the prefix
        // rather than a substring keeps the interpolated error out of the match, so only a
        // deliberate reword of `:280` breaks it. Only the bounds fetch can fail in this test.
        XCTAssertEqual(loggedErrors.count, 1, "Expected only the bounds failure to be logged")
        XCTAssertTrue(
            loggedErrors.first?.hasPrefix("Error fetching category price range:") == true,
            "Expected the bounds failure log; got: \(loggedErrors)"
        )
        XCTAssertNil(sut.priceBounds)

        XCTAssertEmitsValue(from: sut.$priceBounds, where: { $0 != nil }, afterTrigger: { self.sut.viewDidAppear() })

        XCTAssertEqual(boundsFetches, 2)
        XCTAssertEqual(sut.priceBounds?.minimum, 10)
    }

    func test_applying_filters_clears_a_stale_transient_error() async {
        // The Snackbar describes the previous result set; left up over a freshly filtered listing
        // it reads as the filter having failed.
        sut = makeSUT(category: "clothing")
        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.prefix(3)))
        }
        XCTAssertEmitsValue(from: sut.$state, afterTrigger: { self.sut.viewDidAppear() })

        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            throw BFFRequestError(type: .serverError(status: 503))
        }
        await sut.refresh()
        XCTAssertEqual(sut.transientError, .init(request: .refresh, error: .serverError))

        mockProductListing.onProductListPageCalled = { _, _, _, _ in
            ProductListing.fixture(products: Array(Product.fixtures.suffix(2)))
        }
        XCTAssertEmitsValue(
            from: sut.$state,
            where: { $0.isSuccess },
            afterTrigger: { self.sut.didApplyFilters(.init(minPrice: 40), sort: nil) }
        )

        XCTAssertNil(sut.transientError)
    }

    func test_a_page_in_flight_when_filters_change_cannot_overwrite_the_filtered_result() async {
        // The filter bar stays tappable during a load-more, so its response can land after the
        // filter has redefined the result set. Committing it would put the pre-filter products
        // and cursor back over the newly filtered listing.
        sut = makeSUT(category: "clothing")
        let stale = Array(Product.fixtures.prefix(3))
        let fresh = Array(Product.fixtures.suffix(2))
        let gate = FetchGate()
        let firstFetchStarted = expectation(description: "stale page in flight")

        mockProductListing.onProductListPageCalled = { _, after, _, filters in
            if filters == nil {
                await gate.recordAndMaybeWait(signal: firstFetchStarted)
                return ProductListing.fixture(
                    pagination: .fixture(endCursor: "stale-cursor", hasNextPage: true),
                    products: stale
                )
            }
            XCTAssertNil(after, "The filtered fetch must start from page 1")
            return ProductListing.fixture(pagination: .fixture(hasNextPage: false), products: fresh)
        }

        sut.viewDidAppear()
        await fulfillment(of: [firstFetchStarted], timeout: 1)

        // Redefine the result set while the first fetch is suspended, then let it complete.
        sut.didApplyFilters(.init(minPrice: 40), sort: nil)
        XCTAssertEmitsValue(from: sut.$state, where: { $0.isSuccess }, afterTrigger: { Task { await gate.open() } })

        XCTAssertEqual(sut.products.map(\.id), fresh.map(\.id), "The stale page must not win")
        XCTAssertEqual(sut.filters?.minPrice, 40)
    }

    private func money(_ amount: Int) -> Money {
        Money(currencyCode: "GBP", amount: amount, amountFormatted: "")
    }
}

private final class NextPageRecorder {
    let page1 = Array(Product.fixtures.prefix(3))
    let page2 = Array(Product.fixtures.suffix(2))
    var cursors: [String?] = []
    var errorWhenResent: ProductListingTransientError?
}

/// Test gate that holds the first fetch suspended until released, and counts how many fetches ran —
/// so a concurrent-fetch guard can be exercised deterministically (no sleeps, no races).
private actor FetchGate {
    private var continuation: CheckedContinuation<Void, Never>?
    private var opened = false
    private(set) var entries = 0

    func recordAndMaybeWait(signal: XCTestExpectation, secondSignal: XCTestExpectation? = nil) async {
        entries += 1
        guard entries == 1 else {
            secondSignal?.fulfill()
            return
        }
        signal.fulfill()
        guard !opened else { return }
        await withCheckedContinuation { continuation = $0 }
    }

    func open() {
        opened = true
        continuation?.resume()
        continuation = nil
    }
}

private final class CursorRecorder {
    var all: [String?] = []
}

private final class SearchRecorder {
    struct Search: Equatable {
        let searchTerm: String
        let after: String?
        let sort: String?
        let filters: ProductFilterInput?
    }

    var all: [Search] = []
}
