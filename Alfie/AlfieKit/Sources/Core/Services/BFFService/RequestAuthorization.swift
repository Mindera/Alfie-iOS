import Apollo
import Foundation

enum BFFCredential: Equatable {
    case apiKey(String)
    case customerToken(String)

    var value: String {
        switch self {
        case .apiKey(let value), .customerToken(let value):
            return value
        }
    }
}

/// Travels with one operation: names the customer token it must be sent with, if any, and keeps
/// the credential it was last sent with for whoever reads its outcome.
final class RequestAuthorization: RequestContext {
    let customerToken: String?
    private let lock = NSLock()
    private var sent: BFFCredential?

    init(customerToken: String?) {
        self.customerToken = customerToken
    }

    var sentCustomerToken: String? {
        guard case .customerToken(let token) = lock.withLock({ sent }) else {
            return nil
        }
        return token
    }

    func record(sent credential: BFFCredential?) {
        lock.withLock { sent = credential }
    }
}
