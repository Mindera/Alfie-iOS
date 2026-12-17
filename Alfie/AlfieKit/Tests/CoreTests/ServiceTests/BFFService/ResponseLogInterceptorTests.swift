import Apollo
import ApolloAPI
import BFFGraph
@testable import Core
import Foundation
import Mocks
import XCTest

final class ResponseLogInterceptorTests: XCTestCase {
    private var mockLogger: MockLogger!
    private var chain: MockRequestChain!
    private var loggedMessages: [String]!

    override func setUpWithError() throws {
        try super.setUpWithError()
        loggedMessages = []
        mockLogger = MockLogger()
        mockLogger.onLogCalled = { [unowned self] _, message in loggedMessages.append(message) }
        chain = MockRequestChain()
    }

    override func tearDownWithError() throws {
        mockLogger = nil
        chain = nil
        loggedMessages = nil
        try super.tearDownWithError()
    }

    func test_the_customer_token_is_not_written_to_the_log() {
        let operation = BFFGraphAPI.CustomerLoginWithPasswordMutation(email: "casey@example.com", password: "secret")

        intercept(operation, bodyJSON: #"{"data":{"customerLoginWithPassword":{"token":"customer-token"}}}"#)

        XCTAssertFalse(loggedMessages.contains { $0.contains("customer-token") })
    }

    func test_the_customer_profile_is_not_written_to_the_log() {
        intercept(BFFGraphAPI.MeQuery(), bodyJSON: #"{"data":{"me":{"email":"casey@example.com"}}}"#)

        XCTAssertFalse(loggedMessages.contains { $0.contains("casey@example.com") })
    }

    func test_any_other_response_body_is_still_logged() {
        intercept(BFFGraphAPI.CustomerLoginMethodQuery(), bodyJSON: #"{"data":{"customerLoginMethod":"PASSWORD"}}"#)

        XCTAssertTrue(loggedMessages.contains { $0.contains(#""customerLoginMethod":"PASSWORD""#) })
    }

    func test_the_response_travels_down_the_chain_after_being_logged() {
        intercept(BFFGraphAPI.MeQuery(), bodyJSON: "{}")

        XCTAssertEqual(chain.proceedCount, 1)
    }

    private func intercept<Operation: GraphQLOperation>(_ operation: Operation, bodyJSON: String) {
        ResponseLogInterceptor(log: mockLogger).interceptAsync(
            chain: chain,
            request: InterceptorTestHelpers.makeRequest(for: operation),
            response: InterceptorTestHelpers.makeResponse(for: operation, bodyJSON: bodyJSON)
        ) { _ in }
    }
}
