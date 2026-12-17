import Foundation
import SwiftUI

public protocol HomeViewModelProtocol: ObservableObject {
    var homeTitle: String { get }
    var heroBanners: [HomeHeroBanner] { get }
    var fullScreenCover: AnyView? { get set }

    func didTapDebugMenu()
    func didTapMyAccount()
    func didTapSearch()
    func didTapScan()
}
