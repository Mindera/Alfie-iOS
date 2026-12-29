import AuthenticationServices

enum WebAuthenticationOutcome {
    /// `.success(nil)` is the Shopper closing the page. The system also reports a callback domain the
    /// app is not associated with as `canceledLogin`, telling it apart only by a failure reason.
    static func result(callback: URL?, error: Error?) -> Result<URL?, Error> {
        if let callback {
            return .success(callback)
        }
        guard let error else {
            return .failure(ASWebAuthenticationSessionError(.presentationContextInvalid))
        }
        return isClosedByShopper(error) ? .success(nil) : .failure(error)
    }

    private static func isClosedByShopper(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == ASWebAuthenticationSessionErrorDomain
            && error.code == ASWebAuthenticationSessionError.canceledLogin.rawValue
            && error.localizedFailureReason == nil
    }
}
