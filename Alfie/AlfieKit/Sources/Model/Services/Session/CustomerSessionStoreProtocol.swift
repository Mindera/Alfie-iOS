import Foundation

public protocol CustomerSessionStoreProtocol: AnyObject {
    var session: StoredCustomerSession? { get }

    func save(_ session: StoredCustomerSession) throws
    func delete() throws
    func forgetEvenIfDeleteFails()
    func forgetWithoutDeleting()
    func recallForgotten()
}
