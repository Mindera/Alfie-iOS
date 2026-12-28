import Foundation
import Model

public final class MockInstallIdentityFile: InstallIdentityFileProtocol {
    public struct Unset: Error {}

    public var contents: Data?

    public init() {}

    public static func storing(_ contents: String? = nil) -> MockInstallIdentityFile {
        let mock = MockInstallIdentityFile()
        mock.contents = contents.map { Data($0.utf8) }
        mock.onReadCalled = { [unowned mock] in
            guard let contents = mock.contents else {
                throw CocoaError(.fileReadNoSuchFile)
            }
            return contents
        }
        mock.onWriteCalled = { [unowned mock] in mock.contents = $0 }
        mock.onRemoveCalled = { [unowned mock] in
            guard mock.contents != nil else {
                throw CocoaError(.fileNoSuchFile)
            }
            mock.contents = nil
        }
        return mock
    }

    public var onReadCalled: (() throws -> Data)?
    public func read() throws -> Data {
        guard let data = try onReadCalled?() else {
            throw Unset()
        }
        return data
    }

    public var onWriteCalled: ((Data) throws -> Void)?
    public func write(_ data: Data) throws {
        try onWriteCalled?(data)
    }

    public var onRemoveCalled: (() throws -> Void)?
    public func remove() throws {
        try onRemoveCalled?()
    }
}
