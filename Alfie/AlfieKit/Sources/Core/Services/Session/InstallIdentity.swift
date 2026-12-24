import AlicerceLogging
import Foundation
import Model

public final class InstallIdentity: InstallIdentityProtocol {
    private let file: InstallIdentityFileProtocol
    private let log: Logger
    private let makeId: () -> UUID
    private let lock = NSLock()
    private var cached: String?
    private var failedReset: Error?

    public init(file: InstallIdentityFileProtocol, log: Logger, makeId: @escaping () -> UUID = UUID.init) {
        self.file = file
        self.log = log
        self.makeId = makeId
    }

    public func current() throws -> String {
        try lock.withLock {
            if let failedReset {
                throw failedReset
            }
            if let cached {
                return cached
            }
            let id = try stored() ?? minted()
            cached = id
            return id
        }
    }

    public func reset() throws {
        try lock.withLock {
            cached = nil
            failedReset = nil
            do {
                try file.remove()
            } catch let error as CocoaError where error.code == .fileNoSuchFile {
                return
            } catch {
                log.error("Removing the install id failed: \(error)")
                failedReset = error
                throw error
            }
        }
    }

    // MARK: - Private

    /// Only a file that does not exist reads as no id. Any other failure throws, so a file the
    /// device cannot hand over yet is never taken for a fresh install.
    private func stored() throws -> String? {
        do {
            let id = String(decoding: try file.read(), as: UTF8.self)
            return UUID(uuidString: id) == nil ? nil : id
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        } catch {
            log.error("Reading the install id failed: \(error)")
            throw error
        }
    }

    private func minted() throws -> String {
        let id = makeId().uuidString
        do {
            try file.write(Data(id.utf8))
        } catch {
            log.error("Writing the install id failed: \(error)")
            throw error
        }
        return id
    }
}
