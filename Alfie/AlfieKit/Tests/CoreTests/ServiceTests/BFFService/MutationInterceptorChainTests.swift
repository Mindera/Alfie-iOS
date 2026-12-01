import AlicerceLogging
import Apollo
import ApolloAPI
import BFFGraph
@testable import Core
import Foundation
import Mocks
import XCTest

/// Mutations are not idempotent: a retried `addToCart` adds the line twice.
final class MutationInterceptorChainTests: XCTestCase {
    // MARK: - Retry

    func test_a_transient_failure_on_a_mutation_is_not_retried_so_an_add_cannot_double_add() {
        let chain = MockRequestChain()
        let interceptor = RetryInterceptor()

        interceptor.interceptAsync(
            chain: chain,
            request: InterceptorTestHelpers.makeMutationRequest(),
            response: InterceptorTestHelpers.makeMutationResponse(status: 503),
            completion: { _ in }
        )

        XCTAssertEqual(chain.retryCount, 0, "A retried addToCart would add the same line twice")
        XCTAssertEqual(chain.proceedCount, 1, "The failure must still travel down the chain")
    }

    func test_the_same_transient_failure_on_a_query_is_retried() {
        // Guards the exclusion above from over-reaching: queries keep their retries.
        let chain = MockRequestChain()
        let interceptor = RetryInterceptor(configuration: .init(scheduleRetry: { _, work in work() }))

        interceptor.interceptAsync(
            chain: chain,
            request: InterceptorTestHelpers.makeRequest(),
            response: InterceptorTestHelpers.makeResponse(status: 503),
            completion: { _ in }
        )

        XCTAssertEqual(chain.retryCount, 1)
    }

    // MARK: - Cache

    func test_a_mutation_chain_omits_cache_read_and_write() {
        let chain = makeProvider().interceptors(for: BFFGraphAPI.AddToCartMutation(
            input: BFFGraphAPI.AddToCartInput(cartId: "cart-1", lines: [])
        ))

        XCTAssertFalse(chain.contains { $0 is CacheReadInterceptor })
        XCTAssertFalse(chain.contains { $0 is CacheWriteInterceptor })
    }

    func test_a_query_chain_omits_cache_read_and_write() {
        let chain = makeProvider().interceptors(for: BFFGraphAPI.ProductListQuery(
            collectionHandle: "test",
            after: .none,
            limit: 1,
            filters: .none
        ))

        XCTAssertFalse(chain.contains { $0 is CacheReadInterceptor })
        XCTAssertFalse(chain.contains { $0 is CacheWriteInterceptor })
    }

    // MARK: - Authorization

    func test_the_api_key_is_attached_before_the_request_is_sent() throws {
        let chain = makeProvider().interceptors(for: BFFGraphAPI.ProductListQuery(
            collectionHandle: "test",
            after: .none,
            limit: 1,
            filters: .none
        ))

        let authorization = try XCTUnwrap(chain.firstIndex { $0 is AuthorizationInterceptor })
        let fetch = try XCTUnwrap(chain.firstIndex { $0 is NetworkFetchInterceptor })
        XCTAssertLessThan(authorization, fetch)
    }

    // MARK: - Helpers

    private func makeProvider() -> NetworkInterceptorProvider {
        NetworkInterceptorProvider(
            client: URLSessionClient(),
            reachabilityService: MockReachabilityService(),
            apiKeyService: MockBFFApiKeyService(),
            logRequests: false,
            log: Log.DummyLogger()
        )
    }
}
