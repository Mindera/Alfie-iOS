import Foundation
import Model

public protocol SignInViewModelProtocol: ObservableObject {
    var state: ViewState<SignInMethod, SignInFailure> { get }
    var email: String { get set }
    var password: String { get set }
    var isSignInEnabled: Bool { get }
    var isSigningIn: Bool { get }
    var signInFailure: SignInFailure? { get }

    @MainActor
    func loadSignInMethod() async
    @MainActor
    func signIn() async
    func didTapClose()
}
