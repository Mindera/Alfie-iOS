import Foundation
import Model

public struct InstallIdentityFile: InstallIdentityFileProtocol {
    private let url: URL
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.url = URL.applicationSupportDirectory.appendingPathComponent("com.alfie.install.identity")
    }

    public func read() throws -> Data {
        try Data(contentsOf: url)
    }

    public func write(_ data: Data) throws {
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: [.atomic, .noFileProtection])
    }

    public func remove() throws {
        try fileManager.removeItem(at: url)
    }
}
