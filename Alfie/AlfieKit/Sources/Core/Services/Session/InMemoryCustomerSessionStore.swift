import Foundation
import Model

public final class InMemoryCustomerSessionStore: CustomerSessionStoreProtocol {
    private let lock = NSLock()
    private var stored: StoredCustomerSession?

    public init(session: StoredCustomerSession? = nil) {
        self.stored = session
    }

    public var session: StoredCustomerSession? {
        lock.withLock { stored }
    }

    public func save(_ session: StoredCustomerSession) {
        lock.withLock { stored = session }
    }

    public func delete() {
        lock.withLock { stored = nil }
    }

    public func forgetEvenIfDeleteFails() {
        delete()
    }

    public func recallForgotten() {}
}
