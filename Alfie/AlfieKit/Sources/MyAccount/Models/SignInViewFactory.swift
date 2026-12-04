import Model
import SwiftUI

public enum SignInViewFactory {
    public static func make(sessionService: SessionServiceProtocol, present: @escaping PresentCover) -> AnyView {
        AnyView(
            SignInView(
                viewModel: SignInViewModel(sessionService: sessionService) { present(nil) }
            )
        )
    }
}
