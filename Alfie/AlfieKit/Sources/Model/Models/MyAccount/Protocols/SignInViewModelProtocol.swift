import Foundation

public protocol SignInViewModelProtocol: ObservableObject {
    var state: ViewState<SignInMethod, SignInFailure> { get }
    var email: String { get set }
    var password: String { get set }
    var isSignInEnabled: Bool { get }
    var submission: ViewState<Never, SignInFailure>? { get }

    @MainActor
    func loadSignInMethod() async
    @MainActor
    func signIn() async
    func didTapClose()
}
