@testable import Core
import Foundation
import Mocks
import Model
import Security
import XCTest

final class KeychainCustomerSessionStoreTests: XCTestCase {
    private static let thisInstall = "this-install"
    private static let casey = StoredCustomerSession(
        token: "customer-token",
        expiresAt: Date(timeIntervalSinceReferenceDate: 0),
        displayName: "Casey"
    )
    private static let caseyJSON = #"{"token":"customer-token","expiresAt":0,"displayName":"Casey"}"#

    private var keychain: MockKeychain!
    private var installIdentity: MockInstallIdentity!
    private var sut: KeychainCustomerSessionStore!

    override func setUpWithError() throws {
        try super.setUpWithError()
        keychain = .storing()
        installIdentity = MockInstallIdentity()
        installIdentity.onCurrentCalled = { Self.thisInstall }
        sut = makeSUT()
    }

    override func tearDownWithError() throws {
        sut = nil
        installIdentity = nil
        keychain = nil
        try super.tearDownWithError()
    }

    // MARK: - Whose sign-in it is

    func test_session_is_the_stored_sign_in_that_carries_the_id_of_this_install() {
        keychain.item = Self.item(installId: Self.thisInstall)

        let session = sut.session

        XCTAssertEqual(session, Self.casey)
    }

    func test_session_is_nil_and_the_stored_sign_in_is_deleted_when_it_carries_the_id_of_another_install() {
        keychain.item = Self.item(installId: "another-install")

        let session = sut.session

        XCTAssertNil(session)
        XCTAssertNil(keychain.item)
    }

    /// The format builds without the install id wrote. None was distributed with sign-in, so
    /// nobody is signed out by this (#313, Rollout).
    func test_session_is_nil_and_the_stored_sign_in_is_deleted_when_it_carries_no_install_id() {
        keychain.item = Data(Self.caseyJSON.utf8)

        let session = sut.session

        XCTAssertNil(session)
        XCTAssertNil(keychain.item)
    }

    func test_session_is_nil_and_the_item_is_deleted_when_it_is_not_a_stored_sign_in() {
        keychain.item = Data("garbage".utf8)

        let session = sut.session

        XCTAssertNil(session)
        XCTAssertNil(keychain.item)
    }

    func test_session_is_nil_when_nothing_is_stored() {
        XCTAssertNil(sut.session)
    }

    func test_session_is_nil_and_nothing_is_deleted_when_the_keychain_cannot_be_read() {
        keychain.item = Self.item(installId: "another-install")
        keychain.onCopyMatchingCalled = { _ in (errSecInteractionNotAllowed, nil) }

        let session = sut.session

        XCTAssertNil(session)
        XCTAssertEqual(keychain.item, Self.item(installId: "another-install"))
    }

    /// Without the install id nobody can say whose sign-in this is, so it is neither used nor deleted.
    func test_session_is_nil_and_nothing_is_deleted_when_the_install_id_cannot_be_read() {
        keychain.item = Self.item(installId: Self.thisInstall)
        installIdentity.onCurrentCalled = { throw CocoaError(.fileReadNoPermission) }

        let session = sut.session

        XCTAssertNil(session)
        XCTAssertEqual(keychain.item, Self.item(installId: Self.thisInstall))
    }

    func test_session_is_nil_when_the_sign_in_of_another_install_cannot_be_deleted() {
        keychain.item = Self.item(installId: "another-install")
        keychain.onDeleteCalled = { _ in errSecInteractionNotAllowed }

        let session = sut.session

        XCTAssertNil(session)
    }

    // MARK: - Trying again

    func test_a_sign_in_of_another_install_that_could_not_be_deleted_is_deleted_at_the_next_read() {
        keychain.item = Self.item(installId: "another-install")
        let deleting = keychain.onDeleteCalled
        keychain.onDeleteCalled = { _ in errSecInteractionNotAllowed }
        _ = sut.session
        keychain.onDeleteCalled = deleting

        let session = sut.session

        XCTAssertNil(session)
        XCTAssertNil(keychain.item)
    }

    func test_session_is_the_stored_sign_in_once_the_keychain_can_be_read() {
        keychain.item = Self.item(installId: Self.thisInstall)
        let reading = keychain.onCopyMatchingCalled
        keychain.onCopyMatchingCalled = { _ in (errSecInteractionNotAllowed, nil) }
        _ = sut.session
        keychain.onCopyMatchingCalled = reading

        let session = sut.session

        XCTAssertEqual(session, Self.casey)
    }

    func test_session_is_the_stored_sign_in_once_the_install_id_can_be_read() {
        keychain.item = Self.item(installId: Self.thisInstall)
        installIdentity.onCurrentCalled = { throw CocoaError(.fileReadNoPermission) }
        _ = sut.session
        installIdentity.onCurrentCalled = { Self.thisInstall }

        let session = sut.session

        XCTAssertEqual(session, Self.casey)
    }

    /// A locked device can answer "not found" for an item that is there, so a read finding nothing
    /// is never the last word for the process.
    func test_session_is_the_stored_sign_in_the_keychain_reported_as_not_found_at_an_earlier_read() {
        keychain.item = Self.item(installId: Self.thisInstall)
        let reading = keychain.onCopyMatchingCalled
        keychain.onCopyMatchingCalled = { _ in (errSecItemNotFound, nil) }
        _ = sut.session
        keychain.onCopyMatchingCalled = reading

        let session = sut.session

        XCTAssertEqual(session, Self.casey)
    }

    // MARK: - What is remembered for the process

    func test_the_keychain_is_not_read_again_once_it_handed_over_the_sign_in_of_this_install() {
        keychain.item = Self.item(installId: Self.thisInstall)
        let readCount = countReads()
        _ = sut.session

        _ = sut.session

        XCTAssertEqual(readCount(), 1)
    }

    func test_the_keychain_is_not_read_again_once_the_sign_in_of_another_install_was_deleted() {
        keychain.item = Self.item(installId: "another-install")
        let readCount = countReads()
        _ = sut.session

        _ = sut.session

        XCTAssertEqual(readCount(), 1)
    }

    func test_the_keychain_is_not_read_after_a_delete() throws {
        let readCount = countReads()
        try sut.delete()

        _ = sut.session

        XCTAssertEqual(readCount(), 0)
    }

    // MARK: - Save

    func test_save_stores_the_sign_in_with_the_id_of_this_install() throws {
        try sut.save(Self.casey)

        XCTAssertEqual(
            try storedJSON(),
            [
                "session": ["token": "customer-token", "expiresAt": 0, "displayName": "Casey"],
                "installId": "this-install",
            ] as NSDictionary
        )
    }

    func test_save_keeps_the_sign_in_on_this_device_and_readable_after_first_unlock() throws {
        try sut.save(Self.casey)

        XCTAssertEqual(
            keychain.addedAttributes.first?[kSecAttrAccessible as String] as? String,
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String
        )
    }

    func test_save_throws_and_stores_nothing_when_the_install_id_cannot_be_read() {
        installIdentity.onCurrentCalled = { throw CocoaError(.fileReadNoPermission) }

        XCTAssertThrowsError(try sut.save(Self.casey))

        XCTAssertNil(keychain.item)
    }

    func test_save_throws_when_the_keychain_refuses_the_sign_in() {
        keychain.onAddCalled = { _ in errSecInteractionNotAllowed }

        XCTAssertThrowsError(try sut.save(Self.casey)) { error in
            XCTAssertEqual(error as? KeychainCustomerSessionStoreError, .init(status: errSecInteractionNotAllowed))
        }
    }

    func test_a_sign_in_saved_over_one_of_another_install_that_cannot_be_deleted_is_the_session() throws {
        keychain.item = Self.item(installId: "another-install")
        keychain.onDeleteCalled = { _ in errSecInteractionNotAllowed }
        _ = sut.session

        try sut.save(Self.casey)

        XCTAssertEqual(sut.session, Self.casey)
        XCTAssertEqual(try storedJSON()["installId"] as? String, "this-install")
    }

    /// An app update keeps the install id, so the sign-in one build saved is the next build's (#313, story 6).
    func test_a_saved_sign_in_is_the_session_of_a_new_store_on_the_same_install() throws {
        try sut.save(Self.casey)

        let session = makeSUT().session

        XCTAssertEqual(session, Self.casey)
    }

    func test_a_saved_sign_in_is_not_the_session_of_a_new_store_on_another_install() throws {
        try sut.save(Self.casey)
        installIdentity.onCurrentCalled = { "a-reinstall" }

        let session = makeSUT().session

        XCTAssertNil(session)
        XCTAssertNil(keychain.item)
    }

    // MARK: - Delete

    func test_delete_removes_the_stored_sign_in() throws {
        keychain.item = Self.item(installId: Self.thisInstall)

        try sut.delete()

        XCTAssertNil(keychain.item)
        XCTAssertNil(sut.session)
    }

    func test_delete_throws_and_keeps_the_session_when_the_keychain_refuses() {
        keychain.item = Self.item(installId: Self.thisInstall)
        keychain.onDeleteCalled = { _ in errSecInteractionNotAllowed }

        XCTAssertThrowsError(try sut.delete())

        XCTAssertEqual(sut.session, Self.casey)
    }

    func test_forget_even_if_delete_fails_ends_the_session_when_the_keychain_refuses() {
        keychain.item = Self.item(installId: Self.thisInstall)
        keychain.onDeleteCalled = { _ in errSecInteractionNotAllowed }

        sut.forgetEvenIfDeleteFails()

        XCTAssertNil(sut.session)
    }

    // MARK: - Helpers

    private func makeSUT() -> KeychainCustomerSessionStore {
        KeychainCustomerSessionStore(keychain: keychain, installIdentity: installIdentity, log: MockLogger())
    }

    private static func item(installId: String) -> Data {
        Data(#"{"session":\#(caseyJSON),"installId":"\#(installId)"}"#.utf8)
    }

    private func storedJSON() throws -> NSDictionary {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(keychain.item)) as? NSDictionary)
    }

    private func countReads() -> () -> Int {
        var count = 0
        let reading = keychain.onCopyMatchingCalled
        keychain.onCopyMatchingCalled = { query in
            count += 1
            return reading?(query) ?? (errSecItemNotFound, nil)
        }
        return { count }
    }
}
