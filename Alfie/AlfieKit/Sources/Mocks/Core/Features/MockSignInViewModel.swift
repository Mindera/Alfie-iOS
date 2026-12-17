import Foundation
import Model

public final class MockSignInViewModel: SignInViewModelProtocol {
    public var state: ViewState<SignInMethod, SignInFailure>
    public var email: String
    public var password: String
    public var isSignInEnabled: Bool
    public var submission: ViewState<Never, SignInFailure>?

    public init(
        state: ViewState<SignInMethod, SignInFailure> = .loading,
        email: String = "",
        password: String = "",
        isSignInEnabled: Bool = true,
        submission: ViewState<Never, SignInFailure>? = nil
    ) {
        self.state = state
        self.email = email
        self.password = password
        self.isSignInEnabled = isSignInEnabled
        self.submission = submission
    }

    public var onLoadSignInMethodCalled: (() -> Void)?
    public func loadSignInMethod() async {
        onLoadSignInMethodCalled?()
    }

    public var onSignInCalled: (() -> Void)?
    public func signIn() async {
        onSignInCalled?()
    }

    public var onDidTapCloseCalled: (() -> Void)?
    public func didTapClose() {
        onDidTapCloseCalled?()
    }
}
