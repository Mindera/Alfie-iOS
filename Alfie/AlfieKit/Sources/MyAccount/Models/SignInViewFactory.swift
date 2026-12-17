import SwiftUI

public enum SignInViewFactory {
    public static func make(dependencies: SignInDependencyContainer, present: @escaping PresentCover) -> AnyView {
        AnyView(
            SignInView(
                viewModel: SignInViewModel(dependencies: dependencies) { present(nil) }
            )
        )
    }
}
