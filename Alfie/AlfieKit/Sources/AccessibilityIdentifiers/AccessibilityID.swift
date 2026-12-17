/// Centralised registry of accessibility identifiers used across the app and
/// consumed by UI tests. Identifiers follow the convention:
///
///     screen.component[.subcomponent].type
///
/// Use static constants for fixed elements and pure functions for dynamic ones
/// (always derived from a stable model id, never from an array index).
public enum AccessibilityID {
    /// A row's Remove button is nested under the row's own identifier, so this is the part that
    /// tells the two apart.
    private static let rowRemoveButtonSuffix = ".remove.button"

    // MARK: - Brands

    public enum Brands {
        public static let item = "brands.item.button"
    }

    // MARK: - Bag

    public enum Bag {
        public static let bagView = "bag.list.view"
        public static let grandTotal = "bag.grandTotal.label"
        public static let continueButton = "bag.continue.button"
        public static let emptyState = "bag.emptyState.view"
        public static let errorView = "bag.error.view"
        public static let errorRetryButton = "bag.error.retry.button"

        /// The part of a row identifier a test can know in advance. Line ids are assigned by the
        /// server, so a UI test finds rows by matching this prefix rather than a whole identifier.
        public static let lineItemPrefix = "bag.lineItem."

        /// Returns a line-scoped prefix, keyed on the server-assigned line id rather than a row
        /// index so removing a line does not renumber the rows a UI test is holding on to.
        public static func lineItem(id: String) -> String { lineItemPrefix + id }

        public static let lineItemRemoveButtonSuffix = rowRemoveButtonSuffix

        public static func lineItemRemoveButton(id: String) -> String {
            lineItem(id: id) + lineItemRemoveButtonSuffix
        }
    }

    // MARK: - Categories

    public enum Categories {
        public static let item = "categories.item.button"
        public static let retryButton = "categories.retry.button"
    }

    // MARK: - Shop

    public enum Shop {
        public static let searchInput = "shop.search.input"
        public static let scanButton = "shop.scan.button"
    }

    // MARK: - Search

    public enum Search {
        public static let recentSearchHeaderTitle = "search.recentSearches.title.label"
        public static let recentSearchItem = "search.recentSearches.item.button"
        public static let removeRecentSearchButton = "search.recentSearches.item.remove.button"
        public static let suggestionsLoading = "search.suggestions.loading.view"
        public static let moreProductsButton = "search.suggestions.moreProducts.button"
        public static let suggestionsError = "search.suggestions.error.view"
        public static let suggestionsRetryButton = "search.suggestions.error.retry.button"
        public static let noResults = "search.suggestions.noResults.view"

        public static func keywordSuggestion(value: String) -> String {
            "search.suggestions.keyword.\(value).button"
        }

        public static func brandSuggestion(key: String) -> String {
            "search.suggestions.brand.\(key).button"
        }

        public static func productSuggestion(id: String) -> String {
            "search.suggestions.product.\(id).button"
        }
    }

    // MARK: - SearchBar

    public enum SearchBar {
        public static let input = "searchBar.input.textField"
        public static let clearButton = "searchBar.clear.button"
        public static let dismissButton = "searchBar.dismiss.button"
    }

    // MARK: - ProductCard

    public enum ProductCard {
        public static let card = "productCard.view"
        public static let image = "productCard.image"
        public static let designer = "productCard.designer.label"
        public static let name = "productCard.name.label"
        public static let colour = "productCard.colour.label"
        public static let size = "productCard.size.label"
        public static let price = "productCard.price.view"
        public static let wishlistButton = "productCard.wishlist.button"
    }

    // MARK: - Scanner

    public enum Scanner {
        public static let screen = "scanner.screen"
        public static let title = "scanner.title.label"
        public static let guidance = "scanner.guidance.label"
        public static let back = "scanner.back.button"
        public static let notice = "scanner.notice.label"
        public static let lookup = "scanner.lookup.view"
        public static let failure = "scanner.failure.view"
        public static let openSettings = "scanner.openSettings.button"
        public static let intro = "scanner.intro.view"
        public static let introContinue = "scanner.intro.continue.button"
        public static let introNotNow = "scanner.intro.notNow.button"
    }

    // MARK: - Splash

    public enum Splash {
        public static let screen = "splash.screen"
    }

    // MARK: - TabBar

    public enum TabBar {
        public static let home = "home-tab"
        public static let shop = "shop-tab"
        public static let bag = "bag-tab"
        public static let wishlist = "wishlist-tab"
        public static let account = "account-tab"
    }

    // MARK: - ProductDetails

    public enum ProductDetails {
        public static let titleHeader = "productDetails.title.header"
        public static let productImage = "productDetails.product.image"
        /// The brand line above the product name — this is the view model's `productTitle`. The
        /// in-body product name is `productName`, which used to carry the `productTitle` identifier.
        public static let brandName = "productDetails.brand.name"
        public static let productName = "productDetails.product.name"
        public static let productDescription = "productDetails.description.text"
        /// The `<colour> | Ref. <sku>` line beneath the description.
        public static let descriptionMetadata = "productDetails.description.metadata"
        /// The inline card grid, present whenever the product has more than one colour.
        public static let colourSelector = "productDetails.colour.selector"
        public static let colourSummary = "productDetails.colour.summary"
        public static let sizeSelector = "productDetails.size.selector"
        /// Drawn by the design with no destination behind it — rendered, but not interactive.
        public static let sizeGuideLink = "productDetails.sizeGuide.link"
        /// The line below the selectors stating that the availability they show is online stock.
        public static let availabilityNote = "productDetails.availability.label"
        public static let addToBagButton = "productDetails.addToBag.button"
        /// The stepper that replaces the Add to bag button once the chosen variant is in the bag.
        public static let bagQuantityValue = "productDetails.bagQuantity.value.label"
        public static let bagQuantityDecreaseButton = "productDetails.bagQuantity.decrease.button"
        public static let bagQuantityIncreaseButton = "productDetails.bagQuantity.increase.button"
        public static let addToWishlistButton = "productDetails.addToWishlist.button"
        public static let removeFromWishlistButton = "productDetails.removeFromWishlist.button"
        public static let relatedProductsSection = "productDetails.relatedProducts.section"
        public static let relatedProductsTitleLabel = "productDetails.relatedProducts.title.label"
        public static let errorRetryButton = "productDetails.error.retry.button"

        public static func relatedProductCard(id: String) -> String { "productDetails.relatedProducts.\(id).card" }
        public static func relatedProductWishlistButton(id: String) -> String {
            "productDetails.relatedProducts.\(id).wishlist.button"
        }
        /// The toolbar's share item. The string is the private constant this moved out of
        /// `ToolbarItemProvider`, kept rather than churned — it predates the dotted convention its
        /// siblings follow, and nothing matched it before #129 added the matcher below. Lives
        /// here rather than in a shared toolbar namespace because the PDP is the only screen that
        /// asks `ToolbarItemProvider` for a share item. It is exposed because the PDP's back
        /// button is the system one and carries no identifier of its own, so a test finds back by
        /// ruling this out — the toolbar's only other button.
        public static let shareButton = "share-btn"
    }

    // MARK: - Snackbar

    /// The transient feedback banner, shared by every screen that presents one. Matching on it by
    /// identifier keeps UI tests off the user-facing copy, which is localised and changes freely.
    public enum Snackbar {
        public static let view = "snackbar.view"
        public static let text = "snackbar.text"
        public static let actionButton = "snackbar.action.button"
    }

    // MARK: - ProductListing

    public enum ProductListing {
        public static let screen = "productListing"
        public static let titleHeader = "productListing.title.header"
        public static let filterButton = "productListing.filter.button"
        public static let resultsLabel = "productListing.results.label"
        public static let listStyleGridButton = "productListing.listStyle.grid.button"
        public static let listStyleListButton = "productListing.listStyle.list.button"
        public static let retryButton = "productListing.retry.button"
        public static let filterChips = "productListing.filterChips"

        public static func filterChip(index: Int) -> String { "productListing.filterChip.\(index).button" }

        public static let searchBackButton = "productListing.search.back.button"
        public static let searchBarButton = "productListing.search.bar.button"

        // MARK: Refine sheet

        public static let refineSheet = "productListing.refine.sheet"
        public static let refineCloseButton = "productListing.refine.close.button"
        public static let refineRemoveAllButton = "productListing.refine.removeAll.button"
        /// The sub-screen header's Remove All. Same behaviour as the panel's, but a distinct id —
        /// both are in the hierarchy while a sub-screen is pushed.
        public static let refineSubscreenRemoveAllButton = "productListing.refine.subscreen.removeAll.button"
        public static let refineApplyButton = "productListing.refine.apply.button"
        public static let refineBackButton = "productListing.refine.back.button"
        public static let refinePriceRow = "productListing.refine.price.row"
        public static let refineSortRow = "productListing.refine.sort.row"
        public static let refinePriceMinInput = "productListing.refine.price.min.input"
        public static let refinePriceMaxInput = "productListing.refine.price.max.input"
        public static let refinePriceError = "productListing.refine.price.error"

        /// Returns a row-scoped prefix for composing element identifiers within a listing row.
        /// Append a type suffix for specific elements: `row(id:) + ".image"`, `row(id:) + ".button"`, etc.
        public static func row(id: String) -> String {
            "productListing.row.\(id)"
        }
    }

    // MARK: - Home

    public enum Home {
        public static let titleHeader = "home.title.header"
        public static let searchInput = "home.search.input"
        public static let scanButton = "home.scan.button"
    }

    // MARK: - Account

    public enum Account {
        public static let greetingLabel = "account.greeting.label"
        public static let sectionIcon = "account.section.image"

        public static let addressBookSection = "account.addressBook.section"
        public static let ordersSection = "account.orders.section"
        public static let personalInformationSection = "account.personalInformation.section"
        public static let settingsSection = "account.settings.section"
        public static let signInSection = "account.signIn.section"
        public static let signOutSection = "account.signOut.section"
        public static let walletSection = "account.wallet.section"
        public static let wishlistSection = "account.wishlist.section"
    }

    // MARK: - SignIn

    public enum SignIn {
        public static let titleHeader = "signIn.title.header"
        public static let closeButton = "signIn.close.button"
        public static let loader = "signIn.loader.view"
        public static let retryButton = "signIn.retry.button"
        public static let emailTextField = "signIn.email.textField"
        public static let passwordTextField = "signIn.password.textField"
        public static let failureLabel = "signIn.failure.label"
        public static let signInButton = "signIn.signIn.button"
    }

    // MARK: - Wishlist

    public enum Wishlist {
        public static let titleHeader = "wishlist.title.header"
        public static let grid = "wishlist.grid.view"
        public static let emptyState = "wishlist.emptyState.view"

        public static let itemPrefix = "wishlist.item."
        public static let itemRemoveButtonSuffix = rowRemoveButtonSuffix

        public static func item(id: String) -> String { itemPrefix + id }
        public static func removeButton(id: String) -> String { item(id: id) + itemRemoveButtonSuffix }
    }

    // MARK: - DebugMenu

    public enum DebugMenu {
        public static let searchBarDemoPlaceholderButton = "debugMenu.searchBarDemo.placeholder.button"
        public static let searchBarDemoSearchTermButton = "debugMenu.searchBarDemo.searchTerm.button"
    }
}
