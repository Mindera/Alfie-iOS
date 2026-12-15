import Foundation

public protocol CustomerSessionStoreProtocol: AnyObject {
    var session: StoredCustomerSession? { get }

    func save(_ session: StoredCustomerSession) throws
    func delete() throws
    /// Stops handing the session over for the rest of this launch, even when deleting it fails.
    func forget()
}
