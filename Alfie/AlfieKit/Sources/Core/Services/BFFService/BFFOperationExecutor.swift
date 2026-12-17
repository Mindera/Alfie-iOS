import Apollo
import BFFGraph
import Foundation
import Model

final class BFFOperationExecutor {
    private static let graphqlRateLimitedCodes: Set<String> = ["RATE_LIMITED", "THROTTLED", "ERR_RATE_LIMITED"]

    private let apolloClient: ApolloClient
    private let errorReporter: BFFErrorReporterProtocol?
    private let expiredCustomerToken: () -> String?
    private let signInExpiryHandler = SignInExpiryHandler()

    init(
        apolloClient: ApolloClient,
        errorReporter: BFFErrorReporterProtocol?,
        expiredCustomerToken: @escaping () -> String?
    ) {
        self.apolloClient = apolloClient
        self.errorReporter = errorReporter
        self.expiredCustomerToken = expiredCustomerToken
    }

    func onSignInExpiry(_ handler: @escaping (String) async -> Void) {
        signInExpiryHandler.set(handler)
    }

    /// `mapError` re-labels a failure in terms only the calling operation knows — what a GraphQL
    /// status means depends on what was asked for. It defaults to identity, so an operation with
    /// nothing to add passes failures through untouched.
    func fetch<Query: GraphQLQuery>(
        _ query: Query,
        customerToken: String? = nil,
        mapError: (BFFRequestError) -> BFFRequestError = { $0 }
    ) async throws -> Query.Data {
        try await execute(
            operationName: Query.operationName,
            customerToken: customerToken,
            mapError: mapError
        ) { [apolloClient] authorization, resultHandler in
            apolloClient.fetch(
                query: query,
                cachePolicy: .fetchIgnoringCacheCompletely,
                context: authorization,
                resultHandler: resultHandler
            )
        }
    }

    /// `mapError` as in `fetch(_:mapError:)`.
    func perform<Mutation: GraphQLMutation>(
        _ mutation: Mutation,
        customerToken: String? = nil,
        mapError: (BFFRequestError) -> BFFRequestError = { $0 }
    ) async throws -> Mutation.Data {
        try await execute(
            operationName: Mutation.operationName,
            customerToken: customerToken,
            mapError: mapError
        ) { [apolloClient] authorization, resultHandler in
            apolloClient.perform(
                mutation: mutation,
                publishResultToStore: false,
                context: authorization,
                resultHandler: resultHandler
            )
        }
    }

    // MARK: - Private

    private func execute<Data: RootSelectionSet>(
        operationName: String,
        customerToken: String?,
        mapError: (BFFRequestError) -> BFFRequestError,
        start: @escaping (
            RequestAuthorization,
            @escaping (Result<GraphQLResult<Data>, Error>) -> Void
        ) -> Cancellable
    ) async throws -> Data {
        try Task.checkCancellation()

        if let expiredCustomerToken = expiredCustomerToken() {
            await signInExpiryHandler.handle(expiredCustomerToken)
        }
        let authorization = RequestAuthorization(customerToken: customerToken)

        // Capture Apollo's `Cancellable` in a thread-safe box so the cancellation
        // handler can abort the in-flight request if the caller's task is cancelled
        // (e.g. user backs out of PLP mid-fetch). Without this we'd leak a network
        // round-trip and silently drop the response.
        let box = CancellableBox()
        do {
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                    box.setResumeOnCancel { continuation.resume(throwing: CancellationError()) }
                    let cancellable = start(authorization) { result in
                        box.resumeOnce { continuation.resume(with: Self.outcome(of: result)) }
                    }
                    box.set(cancellable)
                }
            } onCancel: {
                box.cancel()
            }
        } catch let error as BFFRequestError {
            // Mapped before reporting rather than by the caller afterwards: the reporter decides
            // what reaches Crashlytics from the error's type, so an operation that re-labels its own
            // failures has to do it first or the reporter judges a type nobody ends up seeing. An
            // expired cart is a routine empty state, and reporting it as `.generic` filed a
            // non-fatal for it every time.
            let error = mapError(error)
            reportError(error, operationName: operationName)
            if error.isUnauthenticated, let customerToken = authorization.sentCustomerToken {
                await signInExpiryHandler.handle(customerToken)
            }
            throw error
        }
    }

    private func reportError(_ error: BFFRequestError, operationName: String) {
        guard let reporter = errorReporter else { return }
        let httpStatus: Int? = {
            switch error.type {
            case .serverError(let status):
                return status

            default:
                return nil
            }
        }()
        reporter.report(
            error: error,
            operationName: operationName,
            httpStatus: httpStatus,
            graphqlErrorCode: error.graphqlErrorCode
        )
    }

    private static func outcome<Data: RootSelectionSet>(
        of result: Result<GraphQLResult<Data>, Error>
    ) -> Result<Data, BFFRequestError> {
        switch result {
        case .success(let response):
            if let errors = response.errors, !errors.isEmpty {
                return .failure(requestError(from: errors))
            }
            guard let data = response.data else {
                return .failure(BFFRequestError(type: .generic))
            }
            return .success(data)

        case .failure(let error):
            if let bffError = error as? BFFRequestError { return .failure(bffError) }
            if let bffError = requestError(fromRejectedResponse: error) { return .failure(bffError) }
            if isTimeout(error) {
                return .failure(BFFRequestError(type: .timeout, error: error))
            }
            return .failure(BFFRequestError(type: .generic, error: error))
        }
    }

    private static func isTimeout(_ error: Error) -> Bool {
        if case .networkError(_, _, let underlying) = error as? URLSessionClient.URLSessionClientError {
            return isTimeout(underlying)
        }
        return (error as? URLError)?.code == .timedOut
    }

    private static func requestError(from errors: [GraphQLError]) -> BFFRequestError {
        // The status is carried on every failure but interpreted by nobody here: what it means
        // depends on the operation, so the cart operations map their own 404 (see
        // `mappingCartNotFound`).
        requestError(
            code: errors.first?.extensions?["code"] as? String,
            status: errors.first?.extensions?["status"] as? Int,
            message: errors.first?.message
        )
    }

    /// The BFF answers some GraphQL errors with a non-2xx HTTP status (401, 429), which Apollo
    /// rejects before parsing the body, so the error code has to be read from the raw response.
    private static func requestError(fromRejectedResponse error: Error) -> BFFRequestError? {
        guard
            case .invalidResponseCode(let response, let rawData) = error as? ResponseCodeInterceptor.ResponseCodeError,
            let rawData,
            let body = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any],
            let first = (body["errors"] as? [[String: Any]])?.first
        else {
            return nil
        }

        let extensions = first["extensions"] as? [String: Any]
        return requestError(
            code: extensions?["code"] as? String,
            status: extensions?["status"] as? Int ?? response?.statusCode,
            message: first["message"] as? String
        )
    }

    private static func requestError(code: String?, status: Int?, message: String?) -> BFFRequestError {
        let type: BFFRequestError.BFFRequestErrorType = {
            guard let code else { return .generic }
            if graphqlRateLimitedCodes.contains(code) {
                return .rateLimited(retryAfter: nil)
            }
            return .generic
        }()
        return BFFRequestError(type: type, message: message, graphqlErrorCode: code, graphqlErrorStatus: status)
    }
}

private final class SignInExpiryHandler {
    private let lock = NSLock()
    private var handler: ((String) async -> Void)?

    func set(_ handler: @escaping (String) async -> Void) {
        lock.withLock { self.handler = handler }
    }

    func handle(_ customerToken: String) async {
        await lock.withLock { handler }?(customerToken)
    }
}
