import Foundation
import Model

public final class SignInViewModel: SignInViewModelProtocol {
    private let sessionService: SessionServiceProtocol
    private let dismiss: () -> Void
    private var isLoadingSignInMethod = false

    @Published public private(set) var state: ViewState<SignInMethod, SignInFailure> = .loading
    @Published public var email = ""
    @Published public var password = ""
    @Published public private(set) var submission: ViewState<Never, SignInFailure>?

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
        guard !isLoadingSignInMethod else { return }

        isLoadingSignInMethod = true
        defer { isLoadingSignInMethod = false }
        state = .loading
        do {
            switch try await sessionService.signInMethod() {
            case .password:
                state = .success(.password)

            case .hosted:
                try await sessionService.signInOnHostedPage()
                dismiss()
            }
        } catch {
            state = .error(SignInFailure(error: error))
        }
    }

    @MainActor
    public func signIn() async {
        guard isSignInEnabled, submission?.isLoading != true else { return }

        submission = .loading
        do {
            try await sessionService.signIn(email: trimmedEmail, password: password)
            submission = nil
            dismiss()
        } catch {
            submission = .error(SignInFailure(error: error))
        }
    }

    public func didTapClose() {
        dismiss()
    }
}
