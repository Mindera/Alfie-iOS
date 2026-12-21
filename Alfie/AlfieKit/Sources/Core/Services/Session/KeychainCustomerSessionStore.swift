import AlicerceLogging
import Foundation
import Model
import Security

public struct KeychainCustomerSessionStoreError: Error, Equatable {
    public let status: OSStatus
}

public final class KeychainCustomerSessionStore: CustomerSessionStoreProtocol {
    private static let service = "com.alfie.customer.session"
    private static let account = "customer"

    private let log: Logger
    private let lock = NSLock()
    private var cached: StoredCustomerSession?
    private var hasLoaded = false

    public init(log: Logger) {
        self.log = log
    }

    public var session: StoredCustomerSession? {
        lock.withLock {
            if !hasLoaded {
                do {
                    cached = try read()
                    hasLoaded = true
                } catch {
                    cached = nil
                }
            }
            return cached
        }
    }

    public func save(_ session: StoredCustomerSession) throws {
        try lock.withLock {
            try write(session)
            cached = session
            hasLoaded = true
        }
    }

    public func delete() throws {
        try lock.withLock {
            try remove()
            cached = nil
            hasLoaded = true
        }
    }

    public func forgetEvenIfDeleteFails() {
        lock.withLock {
            try? remove()
            cached = nil
            hasLoaded = true
        }
    }

    public func forgetWithoutDeleting() {
        lock.withLock {
            cached = nil
            hasLoaded = true
        }
    }

    public func recallForgotten() {
        lock.withLock { hasLoaded = false }
    }

    // MARK: - Private

    private var itemQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.account,
        ]
    }

    private func read() throws -> StoredCustomerSession? {
        var query = itemQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status != errSecItemNotFound else {
            return nil
        }
        guard status == errSecSuccess, let data = item as? Data else {
            log.error("Reading the customer session from the Keychain failed: status=\(status)")
            throw KeychainCustomerSessionStoreError(status: status)
        }
        guard let stored = try? JSONDecoder().decode(StoredCustomerSession.self, from: data) else {
            log.error("The customer session in the Keychain is unreadable and is being discarded")
            try? remove()
            return nil
        }

        return stored
    }

    private func write(_ session: StoredCustomerSession) throws {
        let data = try JSONEncoder().encode(session)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]

        var status = SecItemUpdate(itemQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(itemQuery.merging(attributes) { $1 } as CFDictionary, nil)
        }
        if status != errSecSuccess {
            log.error("Saving the customer session to the Keychain failed: status=\(status)")
            throw KeychainCustomerSessionStoreError(status: status)
        }
    }

    private func remove() throws {
        let status = SecItemDelete(itemQuery as CFDictionary)
        if status != errSecSuccess, status != errSecItemNotFound {
            log.error("Deleting the customer session from the Keychain failed: status=\(status)")
            throw KeychainCustomerSessionStoreError(status: status)
        }
    }
}
