import AlicerceLogging
import Foundation
import Model
import Security

public struct KeychainCustomerSessionStoreError: Error, Equatable {
    public let status: OSStatus
}

public final class KeychainCustomerSessionStore: CustomerSessionStoreProtocol {
    private struct Item: Codable {
        let session: StoredCustomerSession
        let installId: String
    }

    private enum Reading {
        case ofThisInstall(StoredCustomerSession)
        case ofAnotherInstall
        case notFound
        case unavailable
    }

    private static let service = "com.alfie.customer.session"
    private static let account = "customer"

    private let keychain: KeychainProtocol
    private let installIdentity: InstallIdentityProtocol
    private let log: Logger
    private let lock = NSLock()
    private var cached: StoredCustomerSession?
    private var isSettled = false

    public init(keychain: KeychainProtocol = SystemKeychain(), installIdentity: InstallIdentityProtocol, log: Logger) {
        self.keychain = keychain
        self.installIdentity = installIdentity
        self.log = log
    }

    /// Only the sign-in of this install, and nil until that is known. A read that finds nothing
    /// settles nothing: a locked device can report an item that is there as not found.
    public var session: StoredCustomerSession? {
        lock.withLock {
            if !isSettled {
                switch read() {
                case .ofThisInstall(let session):
                    settle(on: session)

                case .ofAnotherInstall:
                    if (try? remove()) != nil {
                        settle(on: nil)
                    }

                case .notFound, .unavailable:
                    break
                }
            }
            return cached
        }
    }

    public func save(_ session: StoredCustomerSession) throws {
        try lock.withLock {
            try write(Item(session: session, installId: installIdentity.current()))
            settle(on: session)
        }
    }

    public func delete() throws {
        try lock.withLock {
            try remove()
            settle(on: nil)
        }
    }

    public func forgetEvenIfDeleteFails() {
        lock.withLock {
            try? remove()
            settle(on: nil)
        }
    }

    // MARK: - Private

    private var itemQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.account,
        ]
    }

    private func settle(on session: StoredCustomerSession?) {
        cached = session
        isSettled = true
    }

    private func read() -> Reading {
        var query = itemQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        let (status, data) = keychain.copyMatching(query)
        guard status != errSecItemNotFound else {
            return .notFound
        }
        guard status == errSecSuccess, let data else {
            log.error("Reading the customer session from the Keychain failed: status=\(status)")
            return .unavailable
        }
        guard let installId = try? installIdentity.current() else {
            return .unavailable
        }
        guard let item = try? JSONDecoder().decode(Item.self, from: data), item.installId == installId else {
            log.error("The customer session in the Keychain is not of this install and is being discarded")
            return .ofAnotherInstall
        }

        return .ofThisInstall(item.session)
    }

    private func write(_ item: Item) throws {
        let data = try JSONEncoder().encode(item)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]

        var status = keychain.update(itemQuery, with: attributes)
        if status == errSecItemNotFound {
            status = keychain.add(itemQuery.merging(attributes) { $1 })
        }
        if status != errSecSuccess {
            log.error("Saving the customer session to the Keychain failed: status=\(status)")
            throw KeychainCustomerSessionStoreError(status: status)
        }
    }

    private func remove() throws {
        let status = keychain.delete(itemQuery)
        if status != errSecSuccess, status != errSecItemNotFound {
            log.error("Deleting the customer session from the Keychain failed: status=\(status)")
            throw KeychainCustomerSessionStoreError(status: status)
        }
    }
}
