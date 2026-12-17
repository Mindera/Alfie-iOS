import Foundation
import Model

/// The key a UI test run hands the app, sent to whichever endpoint the run uses and never stored.
public final class FixedBFFApiKeyService: BFFApiKeyServiceProtocol {
    public let currentApiKey: String?
    public var storedApiKey: String? { currentApiKey }

    public init(apiKey: String?) {
        self.currentApiKey = apiKey
    }

    public func updateApiKey(_ apiKey: String?) { }
}
