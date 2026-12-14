import Bag
import CategorySelector
import Foundation
import Home
import Model
import MyAccount
import Search
import SharedUI
import SwiftUI
import Wishlist

public struct RootTabView<ViewModel: RootTabViewModelProtocol>: View {
    @StateObject private var viewModel: ViewModel
    @State private var badgeNumbers: [Model.Tab: Int?] = [:]
    @State private var tabBarSize: CGSize = .zero

    public init(viewModel: ViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $viewModel.selectedTab) {
                ForEach(viewModel.tabs, id: \.self) { tab in
                    switch tab {
                    case .bag:
                        BagFlowView(viewModel: viewModel.bagFlowViewModel)
                            .environment(\.tabBarSize, tabBarSize)

                    case .home:
                        HomeFlowView(viewModel: viewModel.homeFlowViewModel)
                            .environment(\.tabBarSize, tabBarSize)

                    case .shop:
                        CategorySelectorFlowView(viewModel: viewModel.categorySelectorFlowViewModel)
                            .environment(\.tabBarSize, tabBarSize)

                    case .wishlist:
                        WishlistFlowView(viewModel: viewModel.wishlistFlowViewModel)
                            .environment(\.tabBarSize, tabBarSize)

                    case .account:
                        MyAccountFlowView(viewModel: viewModel.myAccountFlowViewModel)
                            .environment(\.tabBarSize, tabBarSize)
                    }
                }
                .toolbar(.hidden, for: .tabBar)
            }
            .accentColor(theme.color.contentContentPrimary)
            .snackbarView(configuration: signInExpirySnackbar)
            // The bar is a ZStack layer and the system tab bar is hidden, so nothing reserves its
            // height. Shrink the pages by the measured height instead: a `safeAreaInset` here does
            // not survive each flow's NavigationStack, so scroll views would still run underneath.
            .padding(.bottom, tabBarSize.height)

            if !viewModel.isTabBarHidden {
                CustomTabBarView(
                    tabs: viewModel.tabs,
                    currentTab: $viewModel.selectedTab,
                    bagBadgeValue: viewModel.bagBadgeValue
                ) {
                    viewModel.popToRoot(in: $0)
                }
                .writingSize(
                    to: .init(
                        get: { .zero },
                        set: { size in tabBarSize = size }
                    )
                )
                .transition(.move(edge: .bottom))
                .zIndex(2)
            }

            if let overlay = viewModel.overlay {
                overlay.view
                    .padding(.bottom, overlay.hidesTabBar ? 0 : tabBarSize.height)
                    .zIndex(overlay.hidesTabBar ? 3 : 1)
            }
        }
        .ignoresSafeArea(.keyboard)
        .animation(.easeInOut(duration: 0.3), value: viewModel.isTabBarHidden)
        .onAppear {
            viewModel.isReadyForNavigation = true
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { viewModel.signInCover != nil },
                set: { if !$0 { viewModel.signInCover = nil } }
            )
        ) {
            viewModel.signInCover
        }
    }

    private var signInExpirySnackbar: Binding<SnackbarViewConfiguration?> {
        Binding(
            get: {
                viewModel.isSignInExpiryMessageShown
                    ? .init(
                        text: L10n.SignIn.Expired.message,
                        showCloseButton: true,
                        icon: Icon.warning.image,
                        actionButtonLabel: L10n.SignIn.Button.cta,
                        autoDismissTime: nil,
                        onActionTap: { viewModel.didTapSignInAfterExpiry() }
                    )
                    : nil
            },
            set: { if $0 == nil { viewModel.isSignInExpiryMessageShown = false } }
        )
    }
}
