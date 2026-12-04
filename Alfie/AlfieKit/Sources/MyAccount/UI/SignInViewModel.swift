import Foundation
import Model

public final class SignInViewModel: SignInViewModelProtocol {
    private let sessionService: SessionServiceProtocol
    private let dismiss: () -> Void

    @Published public private(set) var state: ViewState<SignInMethod, SignInFailure> = .loading
    @Published public var email = ""
    @Published public var password = ""
    @Published public private(set) var isSigningIn = false
    @Published public private(set) var signInFailure: SignInFailure?

    public var isSignInEnabled: Bool {
        !trimmedEmail.isEmpty && !password.isEmpty
    }

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public init(dependencies: SignInDependencyContainer, dismiss: @escaping () -> Void) {
        self.sessionService = dependencies.sessionService
        self.dismiss = dismiss
    }

    @MainActor
    public func loadSignInMethod() async {
        state = .loading
        do {
            switch try await sessionService.signInMethod() {
            case .password:
                state = .success(.password)

            case .hosted:
                state = .error(.generic)
            }
        } catch {
            state = .error(SignInFailure(error: error))
        }
    }

    @MainActor
    public func signIn() async {
        guard isSignInEnabled, !isSigningIn else { return }

        isSigningIn = true
        signInFailure = nil
        do {
            try await sessionService.signIn(email: trimmedEmail, password: password)
            isSigningIn = false
            dismiss()
        } catch {
            isSigningIn = false
            signInFailure = SignInFailure(error: error)
        }
    }

    public func didTapClose() {
        dismiss()
    }
}
