import Foundation

public protocol HostedSignInPageProtocol {
    /// Opens the platform's sign-in page and returns the callback link it came back on, or `nil`
    /// when the Shopper closed the page.
    func open(_ url: URL) async throws -> URL?
}
