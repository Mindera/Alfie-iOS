import Foundation

public enum CustomerSessionState: Equatable {
    case signedOut
    case signedIn(displayName: String)

    public var isSignedIn: Bool {
        self != .signedOut
    }
}
