import AccessibilityIdentifiers
import Model
import SharedUI
import SwiftUI
#if DEBUG
import Mocks
#endif

struct SignInView<ViewModel: SignInViewModelProtocol>: View {
    @StateObject private var viewModel: ViewModel

    init(viewModel: ViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        ThemedToolbarButton(
                            icon: .close,
                            accessibilityId: AccessibilityID.SignIn.closeButton,
                            accessibilityLabel: L10n.SignIn.Close.Button.accessibilityLabel
                        ) {
                            viewModel.didTapClose()
                        }
                    }
                    ToolbarItem(placement: .principal) {
                        ThemedToolbarTitle(
                            style: .text(L10n.SignIn.title),
                            accessibilityId: AccessibilityID.SignIn.titleHeader
                        )
                    }
                }
                .modifier(ThemedToolbarModifier())
        }
        .task { await viewModel.loadSignInMethod() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoaderView(circleDiameter: .defaultSmall)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier(AccessibilityID.SignIn.loader)

        case .success:
            form

        case .error(let failure):
            ErrorView(
                title: failure.title,
                message: failure.message,
                buttons: [
                    .init(
                        cta: L10n.SignIn.Error.Retry.cta,
                        accessibilityId: AccessibilityID.SignIn.retryButton
                    ) {
                        Task { await viewModel.loadSignInMethod() }
                    },
                ]
            )
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.sizing.spacingSpacingMd) {
                TextInput(
                    configuration: .init(
                        text: $viewModel.email,
                        label: L10n.SignIn.Email.label,
                        keyboardType: .emailAddress,
                        isError: viewModel.signInFailure == .invalidCredentials,
                        accessibilityIdentifier: AccessibilityID.SignIn.emailTextField
                    )
                )
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                TextInput(
                    configuration: .init(
                        text: $viewModel.password,
                        label: L10n.SignIn.Password.label,
                        isError: viewModel.signInFailure == .invalidCredentials,
                        isSecure: true,
                        accessibilityIdentifier: AccessibilityID.SignIn.passwordTextField
                    )
                )
                .textContentType(.password)

                if let failure = viewModel.signInFailure {
                    Text.build(theme.font.body.small(failure.message))
                        .foregroundStyle(theme.color.contentContentNegative)
                        .accessibilityIdentifier(AccessibilityID.SignIn.failureLabel)
                }

                ThemedButton(
                    text: L10n.SignIn.Button.cta,
                    isDisabled: .constant(!viewModel.isSignInEnabled),
                    isLoading: .constant(viewModel.isSigningIn),
                    isFullWidth: true
                ) {
                    Task { await viewModel.signIn() }
                }
                .accessibilityIdentifier(AccessibilityID.SignIn.signInButton)
            }
            .padding(.horizontal, theme.sizing.spacingSpacingMd)
            .padding(.vertical, theme.sizing.spacingSpacingLg)
        }
    }
}

#if DEBUG
#Preview("Form") {
    SignInView(
        viewModel: SignInViewModel(dependencies: previewDependencies { .password }) { }
    )
}

#Preview("Failure") {
    SignInView(
        viewModel: SignInViewModel(dependencies: previewDependencies { throw BFFRequestError(type: .noInternet) }) { }
    )
}

private func previewDependencies(method: @escaping () async throws -> SignInMethod) -> SignInDependencyContainer {
    let session = MockSessionService()
    session.onSignInMethodCalled = method
    return SignInDependencyContainer(sessionService: session)
}
#endif
