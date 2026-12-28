import Foundation
import Model

public final class MockInstallIdentity: InstallIdentityProtocol {
    public struct Unset: Error {}

    public init() {}

    public var onCurrentCalled: (() throws -> String)?
    public func current() throws -> String {
        guard let id = try onCurrentCalled?() else {
            throw Unset()
        }
        return id
    }

    public var onResetCalled: (() throws -> Void)?
    public func reset() throws {
        try onResetCalled?()
    }
}
