import Model
import SwiftUI

public final class MyAccountDependencyContainer {
    let configurationService: ConfigurationServiceProtocol
    let sessionService: SessionServiceProtocol
    /// Builds the Settings screen at the composition root, wired to the caller's `PresentCover`.
    let makeSettingsView: (@escaping PresentCover) -> AnyView
    let makeSignInView: (@escaping PresentCover) -> AnyView

    public init(
        configurationService: ConfigurationServiceProtocol,
        sessionService: SessionServiceProtocol,
        makeSettingsView: @escaping (@escaping PresentCover) -> AnyView,
        makeSignInView: @escaping (@escaping PresentCover) -> AnyView
    ) {
        self.configurationService = configurationService
        self.sessionService = sessionService
        self.makeSettingsView = makeSettingsView
        self.makeSignInView = makeSignInView
    }
}
