import Foundation
import Model

public final class InMemoryCustomerSessionStore: CustomerSessionStoreProtocol {
    private let lock = NSLock()
    private var stored: StoredCustomerSession?
    private var isForgotten = false

    public init(session: StoredCustomerSession? = nil) {
        self.stored = session
    }

    public var session: StoredCustomerSession? {
        lock.withLock { isForgotten ? nil : stored }
    }

    public func save(_ session: StoredCustomerSession) {
        lock.withLock {
            stored = session
            isForgotten = false
        }
    }

    public func delete() {
        lock.withLock { stored = nil }
    }

    public func forgetEvenIfDeleteFails() {
        delete()
    }

    public func forgetWithoutDeleting() {
        lock.withLock { isForgotten = true }
    }

    public func recallForgotten() {
        lock.withLock { isForgotten = false }
    }
}
