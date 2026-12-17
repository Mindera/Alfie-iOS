import AuthenticationServices
import Model
import UIKit

@MainActor
public final class WebAuthenticationHostedSignInPage: NSObject, HostedSignInPageProtocol {
    private let callbackHost: String
    private let callbackPath: String
    private var session: ASWebAuthenticationSession?
    private var continuation: CheckedContinuation<URL?, Error>?

    public nonisolated init(callbackHost: String, callbackPath: String) {
        self.callbackHost = callbackHost
        self.callbackPath = callbackPath
    }

    public func open(_ url: URL) async throws -> URL? {
        guard session == nil else {
            throw ASWebAuthenticationSessionError(.presentationContextInvalid)
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let session = ASWebAuthenticationSession(
                url: url,
                callback: .https(host: callbackHost, path: callbackPath)
            ) { [weak self] callback, error in
                Task { @MainActor in self?.finish(callback: callback, error: error) }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = true
            self.session = session

            if !session.start() {
                finish(callback: nil, error: ASWebAuthenticationSessionError(.presentationContextInvalid))
            }
        }
    }

    private func finish(callback: URL?, error: Error?) {
        guard let continuation else { return }
        self.continuation = nil
        session = nil

        if let callback {
            continuation.resume(returning: callback)
        } else if let error, Self.isClosedByShopper(error) {
            continuation.resume(returning: nil)
        } else {
            continuation.resume(throwing: error ?? ASWebAuthenticationSessionError(.presentationContextInvalid))
        }
    }

    /// The system also reports a callback domain the app is not associated with as `canceledLogin`,
    /// telling it apart only by a failure reason.
    private static func isClosedByShopper(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == ASWebAuthenticationSessionErrorDomain
            && error.code == ASWebAuthenticationSessionError.canceledLogin.rawValue
            && error.localizedFailureReason == nil
    }
}

extension WebAuthenticationHostedSignInPage: ASWebAuthenticationPresentationContextProviding {
    public nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
                .first(where: \.isKeyWindow) ?? ASPresentationAnchor()
        }
    }
}
