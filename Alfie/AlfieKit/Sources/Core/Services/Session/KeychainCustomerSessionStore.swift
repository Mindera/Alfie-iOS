import AlicerceLogging
import Foundation
import Model
import Security

public final class KeychainCustomerSessionStore: CustomerSessionStoreProtocol {
    public static let defaultService = "com.alfie.customer.session"

    private static let account = "customer"

    private let service: String
    private let log: Logger
    private let lock = NSLock()
    private var cached: StoredCustomerSession?
    private var hasLoaded = false

    public init(service: String = KeychainCustomerSessionStore.defaultService, log: Logger) {
        self.service = service
        self.log = log
    }

    public var session: StoredCustomerSession? {
        lock.withLock {
            if !hasLoaded {
                cached = read()
                hasLoaded = true
            }
            return cached
        }
    }

    public func save(_ session: StoredCustomerSession) {
        lock.withLock {
            cached = session
            hasLoaded = true
            write(session)
        }
    }

    public func delete() {
        lock.withLock {
            cached = nil
            hasLoaded = true
            remove()
        }
    }

    // MARK: - Private

    private var itemQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: Self.account,
        ]
    }

    private func read() -> StoredCustomerSession? {
        var query = itemQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            if status != errSecItemNotFound {
                log.error("Reading the customer session from the Keychain failed: status=\(status)")
            }
            return nil
        }

        return try? JSONDecoder().decode(StoredCustomerSession.self, from: data)
    }

    private func write(_ session: StoredCustomerSession) {
        guard let data = try? JSONEncoder().encode(session) else { return }

        remove()
        var attributes = itemQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status != errSecSuccess {
            log.error("Saving the customer session to the Keychain failed: status=\(status)")
        }
    }

    private func remove() {
        let status = SecItemDelete(itemQuery as CFDictionary)
        if status != errSecSuccess, status != errSecItemNotFound {
            log.error("Deleting the customer session from the Keychain failed: status=\(status)")
        }
    }
}
