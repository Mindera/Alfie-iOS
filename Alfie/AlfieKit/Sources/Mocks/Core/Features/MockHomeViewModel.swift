import Foundation
import Model
import SwiftUI

public class MockHomeViewModel: HomeViewModelProtocol {
    public var homeTitle: String = "Home"
    public var heroBanners: [HomeHeroBanner] = HomeHeroBanner.placeholders
    public var fullScreenCover: AnyView?

    public var onDidTapDebugMenuCalled: (() -> Void)?
    public func didTapDebugMenu() {
        onDidTapDebugMenuCalled?()
    }

    public var onDidTapMyAccountCalled: (() -> Void)?
    public func didTapMyAccount() {
        onDidTapMyAccountCalled?()
    }

    public var onDidTapSearchCalled: (() -> Void)?
    public func didTapSearch() {
        onDidTapSearchCalled?()
    }

    public var onDidTapScanCalled: (() -> Void)?
    public func didTapScan() {
        onDidTapScanCalled?()
    }

    public init() { }
}
