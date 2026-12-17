import Foundation
import SwiftUI

public protocol AccountViewModelProtocol: ObservableObject {
    var sectionList: [AccountSection] { get }
    var sessionSection: AccountSection { get }
    var greeting: String? { get }
    var fullScreenCover: AnyView? { get set }
    var hasSignOutFailed: Bool { get set }

    func didTapWishlist()
    func didTapSignIn()
    @MainActor
    func didTapSignOut() async
    func didTapSettings()
}
