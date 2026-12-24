import Foundation

public protocol InstallIdentityProtocol: AnyObject {
    func current() throws -> String
    func reset() throws
}
