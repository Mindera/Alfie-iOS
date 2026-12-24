import AlicerceLogging
import AuthenticationServices
import Model
import UIKit

@MainActor
public final class WebAuthenticationHostedSignInPage: NSObject, HostedSignInPageProtocol {
    private let callbackHost: String
    private let callbackPath: String
    private let log: Logger
    private var session: ASWebAuthenticationSession?
    private var continuation: CheckedContinuation<URL?, Error>?

    public nonisolated init(callbackHost: String, callbackPath: String, log: Logger) {
        self.callbackHost = callbackHost
        self.callbackPath = callbackPath
        self.log = log
    }

    public func open(_ url: URL) async throws -> URL? {
        guard session == nil else {
            throw ASWebAuthenticationSessionError(.presentationContextInvalid)
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let session = makeSession(url: url) { [weak self] callback, error in
                Task { @MainActor in self?.finish(callback: callback, error: error) }
            }
            self.session = session

            if !session.start() {
                finish(callback: nil, error: ASWebAuthenticationSessionError(.presentationContextInvalid))
            }
        }
    }

    func makeSession(
        url: URL,
        completion: @escaping ASWebAuthenticationSession.CompletionHandler
    ) -> ASWebAuthenticationSession {
        let session = ASWebAuthenticationSession(
            url: url,
            callback: .https(host: callbackHost, path: callbackPath),
            completionHandler: completion
        )
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = true
        return session
    }

    private func finish(callback: URL?, error: Error?) {
        guard let continuation else { return }
        self.continuation = nil
        session = nil

        let result = WebAuthenticationOutcome.result(callback: callback, error: error)
        if case .failure(let failure) = result {
            log.error("hosted sign-in page failed: \(failure)")
        }
        continuation.resume(with: result)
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
