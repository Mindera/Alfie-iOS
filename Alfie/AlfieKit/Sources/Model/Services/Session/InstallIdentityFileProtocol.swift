import Foundation

public protocol InstallIdentityFileProtocol {
    func read() throws -> Data
    func write(_ data: Data) throws
    func remove() throws
}
