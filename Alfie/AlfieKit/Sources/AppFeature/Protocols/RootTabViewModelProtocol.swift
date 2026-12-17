import Bag
import CategorySelector
import Foundation
import Home
import Model
import MyAccount
import SwiftUI
import Wishlist

public protocol RootTabViewModelProtocol: ObservableObject {
    associatedtype BagFlowViewModel: BagFlowViewModelProtocol
    associatedtype CategorySelectorFlowViewModel: CategorySelectorFlowViewModelProtocol
    associatedtype HomeFlowViewModel: HomeFlowViewModelProtocol
    associatedtype WishlistFlowViewModel: WishlistFlowViewModelProtocol

    var tabs: [Model.Tab] { get }
    var selectedTab: Model.Tab { get set }
    var isTabBarHidden: Bool { get }
    var isReadyForNavigation: Bool { get set }
    var overlay: TabOverlay? { get }
    /// Total quantity in the cart, for the bag tab's badge. `nil` when there is no badge to show.
    var bagBadgeValue: Int? { get }
    var isSignInExpiryMessageShown: Bool { get set }
    var signInCover: AnyView? { get set }

    var bagFlowViewModel: BagFlowViewModel { get }
    var categorySelectorFlowViewModel: CategorySelectorFlowViewModel { get }
    var homeFlowViewModel: HomeFlowViewModel { get }
    var wishlistFlowViewModel: WishlistFlowViewModel { get }
    var myAccountFlowViewModel: MyAccountFlowViewModel { get }

    func popToRoot(in tab: Model.Tab)
    func navigate(_ route: TabRoute)
    func didTapSignInAfterExpiry()
}
