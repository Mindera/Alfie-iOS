import Foundation
import Model

public final class MockHostedSignInPage: HostedSignInPageProtocol {
    public init() { }

    public var onOpenCalled: ((URL) async throws -> URL?)?
    public func open(_ url: URL) async throws -> URL? {
        guard let onOpenCalled else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return try await onOpenCalled(url)
    }
}
