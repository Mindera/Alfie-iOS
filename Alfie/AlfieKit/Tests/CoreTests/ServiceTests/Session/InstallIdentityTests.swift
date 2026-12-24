@testable import Core
import Foundation
import Mocks
import XCTest

final class InstallIdentityTests: XCTestCase {
    private static let storedId = "11111111-1111-1111-1111-111111111111"
    private static let mintedId = "22222222-2222-2222-2222-222222222222"
    private static let secondMintedId = "33333333-3333-3333-3333-333333333333"

    private var file: MockInstallIdentityFile!
    private var sut: InstallIdentity!

    override func setUpWithError() throws {
        try super.setUpWithError()
        file = .storing()
        sut = makeSUT()
    }

    override func tearDownWithError() throws {
        sut = nil
        file = nil
        try super.tearDownWithError()
    }

    func test_current_is_the_id_in_the_file() throws {
        file.contents = Data(Self.storedId.utf8)

        let id = try sut.current()

        XCTAssertEqual(id, Self.storedId)
    }

    func test_current_mints_an_id_and_writes_it_when_the_file_does_not_exist() throws {
        let id = try sut.current()

        XCTAssertEqual(id, Self.mintedId)
        XCTAssertEqual(file.contents, Data(Self.mintedId.utf8))
    }

    /// An app update keeps the app container, so the id minted by one build is the next build's id (#313, story 6).
    func test_current_is_the_id_an_earlier_launch_minted_rather_than_a_new_one() throws {
        _ = try sut.current()

        let id = try makeSUT(minting: [Self.secondMintedId]).current()

        XCTAssertEqual(id, Self.mintedId)
    }

    /// A file the device cannot hand over yet says nothing about the install: minting here would
    /// turn a locked device into a fresh install (#313, story 10).
    func test_current_throws_and_mints_nothing_when_the_file_cannot_be_read() {
        var writeCount = 0
        file.onReadCalled = { throw CocoaError(.fileReadNoPermission) }
        file.onWriteCalled = { _ in writeCount += 1 }

        XCTAssertThrowsError(try sut.current())

        XCTAssertEqual(writeCount, 0)
    }

    func test_current_reads_the_file_again_after_it_could_not_be_read() throws {
        file.onReadCalled = { throw CocoaError(.fileReadNoPermission) }
        _ = try? sut.current()
        file.onReadCalled = { Data(Self.storedId.utf8) }

        let id = try sut.current()

        XCTAssertEqual(id, Self.storedId)
    }

    /// An id that was never written is gone at the next launch, so handing it out would sign the
    /// Shopper out then.
    func test_current_throws_when_the_minted_id_cannot_be_written() {
        file.onWriteCalled = { _ in throw CocoaError(.fileWriteOutOfSpace) }

        XCTAssertThrowsError(try sut.current())
    }

    func test_current_mints_again_after_the_minted_id_could_not_be_written() throws {
        let storing = file.onWriteCalled
        file.onWriteCalled = { _ in throw CocoaError(.fileWriteOutOfSpace) }
        _ = try? sut.current()
        file.onWriteCalled = storing

        let id = try sut.current()

        XCTAssertEqual(id, Self.secondMintedId)
        XCTAssertEqual(file.contents, Data(Self.secondMintedId.utf8))
    }

    func test_current_mints_an_id_when_the_file_holds_no_id() throws {
        file.contents = Data("not an id".utf8)

        let id = try sut.current()

        XCTAssertEqual(id, Self.mintedId)
        XCTAssertEqual(file.contents, Data(Self.mintedId.utf8))
    }

    func test_current_does_not_read_the_file_again_once_it_has_the_id() throws {
        var readCount = 0
        file.onReadCalled = {
            readCount += 1
            return Data(Self.storedId.utf8)
        }
        _ = try sut.current()

        _ = try sut.current()

        XCTAssertEqual(readCount, 1)
    }

    func test_reset_removes_the_file() throws {
        file.contents = Data(Self.storedId.utf8)

        try sut.reset()

        XCTAssertNil(file.contents)
    }

    func test_current_after_a_reset_is_a_newly_minted_id() throws {
        file.contents = Data(Self.storedId.utf8)
        _ = try sut.current()
        try sut.reset()

        let id = try sut.current()

        XCTAssertEqual(id, Self.mintedId)
    }

    func test_reset_succeeds_when_the_file_does_not_exist() {
        XCTAssertNoThrow(try sut.reset())
    }

    func test_reset_throws_when_the_file_cannot_be_removed() {
        file.onRemoveCalled = { throw CocoaError(.fileWriteNoPermission) }

        XCTAssertThrowsError(try sut.reset())
    }

    /// The file still holds the old id: reading it again would hand the old endpoint's sign-in to
    /// the new one (#313, stories 12 and 13).
    func test_current_throws_after_a_reset_that_could_not_remove_the_file() {
        file.contents = Data(Self.storedId.utf8)
        file.onRemoveCalled = { throw CocoaError(.fileWriteNoPermission) }
        try? sut.reset()

        XCTAssertThrowsError(try sut.current())

        XCTAssertEqual(file.contents, Data(Self.storedId.utf8))
    }

    private func makeSUT(minting ids: [String] = [mintedId, secondMintedId]) -> InstallIdentity {
        var remaining = ids.compactMap(UUID.init(uuidString:))
        return InstallIdentity(file: file, log: MockLogger()) { remaining.isEmpty ? UUID() : remaining.removeFirst() }
    }
}
