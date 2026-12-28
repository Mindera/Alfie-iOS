import Foundation
import Model
import Security

public final class MockKeychain: KeychainProtocol {
    public var item: Data?
    public private(set) var addedAttributes: [[String: Any]] = []

    public init() {}

    public static func storing(_ item: Data? = nil) -> MockKeychain {
        let mock = MockKeychain()
        mock.item = item
        mock.onCopyMatchingCalled = { [unowned mock] _ in
            mock.item.map { (errSecSuccess, $0) } ?? (errSecItemNotFound, nil)
        }
        mock.onAddCalled = { [unowned mock] attributes in
            mock.item = attributes[kSecValueData as String] as? Data
            return errSecSuccess
        }
        mock.onUpdateCalled = { [unowned mock] _, attributes in
            guard mock.item != nil else {
                return errSecItemNotFound
            }
            mock.item = attributes[kSecValueData as String] as? Data
            return errSecSuccess
        }
        mock.onDeleteCalled = { [unowned mock] _ in
            guard mock.item != nil else {
                return errSecItemNotFound
            }
            mock.item = nil
            return errSecSuccess
        }
        return mock
    }

    public var onCopyMatchingCalled: (([String: Any]) -> (status: OSStatus, data: Data?))?
    public func copyMatching(_ query: [String: Any]) -> (status: OSStatus, data: Data?) {
        onCopyMatchingCalled?(query) ?? (errSecUnimplemented, nil)
    }

    public var onAddCalled: (([String: Any]) -> OSStatus)?
    public func add(_ attributes: [String: Any]) -> OSStatus {
        addedAttributes.append(attributes)
        return onAddCalled?(attributes) ?? errSecUnimplemented
    }

    public var onUpdateCalled: (([String: Any], [String: Any]) -> OSStatus)?
    public func update(_ query: [String: Any], with attributes: [String: Any]) -> OSStatus {
        onUpdateCalled?(query, attributes) ?? errSecUnimplemented
    }

    public var onDeleteCalled: (([String: Any]) -> OSStatus)?
    public func delete(_ query: [String: Any]) -> OSStatus {
        onDeleteCalled?(query) ?? errSecUnimplemented
    }
}
