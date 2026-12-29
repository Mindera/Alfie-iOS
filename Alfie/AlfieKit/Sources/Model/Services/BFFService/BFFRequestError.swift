import Foundation

public struct BFFRequestError: Error {
    public enum BFFRequestErrorType: Equatable {
        case generic
        case emptyResponse
        case noInternet
        case product(BFFProductRequestErrorType)
        case cart(BFFCartRequestErrorType)
        case customer(BFFCustomerRequestErrorType)
        case rateLimited(retryAfter: TimeInterval?)
        case timeout
        case serverError(status: Int)
    }

    public enum BFFProductRequestErrorType: Equatable {
        case noProduct
    }

    public enum BFFCartRequestErrorType: Equatable {
        /// The server does not know the cart the operation named: the stored id is unknown or has
        /// expired. What to do about it is the caller's to decide, and the three callers differ —
        /// a read forgets the id and shows an empty bag, an add starts a fresh cart carrying the
        /// same line, and a remove surfaces the error, because that removal genuinely did not
        /// happen.
        case cartNotFound
    }

    public enum BFFCustomerRequestErrorType: Equatable {
        case invalidCredentials
        case loginStateMismatch
    }

    public let type: BFFRequestErrorType
    public let error: Error?
    public let errorMessage: String?
    public let retryCount: Int
    /// GraphQL error `extensions.code` captured at the source. Surfaces to telemetry
    /// so we can observe what codes the BFF emits in production. `nil` for non-GraphQL
    /// failure paths (HTTP transport errors, timeouts, etc.).
    public let graphqlErrorCode: String?
    /// GraphQL error `extensions.status` captured at the source. This is where the 404-vs-500
    /// discrimination lives, and so the only thing that tells a cart the server has forgotten
    /// apart from a server having a bad day. `nil` on the same non-GraphQL failure paths as
    /// `graphqlErrorCode`.
    public let graphqlErrorStatus: Int?

    public init(
        type: BFFRequestErrorType,
        error: Error? = nil,
        message: String? = nil,
        retryCount: Int = 0,
        graphqlErrorCode: String? = nil,
        graphqlErrorStatus: Int? = nil
    ) {
        self.type = type
        self.error = error
        self.errorMessage = message ?? error?.localizedDescription
        self.retryCount = retryCount
        self.graphqlErrorCode = graphqlErrorCode
        self.graphqlErrorStatus = graphqlErrorStatus
    }

    public var isNotFound: Bool {
        switch type {
        case .product(.noProduct), .emptyResponse:
            return true

        default:
            return false
        }
    }

    /// The BFF refused the credential the call was sent with. Sign-in expiry when that credential
    /// was a customer token.
    public var isUnauthenticated: Bool {
        guard let graphqlErrorCode else { return false }
        return graphqlErrorStatus == GraphQLErrorStatus.unauthorized
            && GraphQLErrorCode.unauthenticatedCodes.contains(graphqlErrorCode)
    }

    /// Re-labels a cart the platform no longer knows — which the BFF reports as `extensions.status`
    /// 404 — as `.cart(.cartNotFound)`, and returns every other failure untouched.
    ///
    /// Applied by the cart operations that name a cart rather than in the shared GraphQL error
    /// mapping, because a 404 only means "this cart is gone" when the request carried a cart id to
    /// begin with. `createCart` carries none, so a 404 from it means something else entirely.
    public func mappingCartNotFound() -> BFFRequestError {
        guard graphqlErrorStatus == GraphQLErrorStatus.notFound else { return self }

        return BFFRequestError(
            type: .cart(.cartNotFound),
            error: error,
            message: errorMessage,
            retryCount: retryCount,
            graphqlErrorCode: graphqlErrorCode,
            graphqlErrorStatus: graphqlErrorStatus
        )
    }

    public func mappingInvalidCredentials() -> BFFRequestError {
        mapping(GraphQLErrorCode.invalidCredentials, to: .invalidCredentials)
    }

    public func mappingLoginStateMismatch() -> BFFRequestError {
        mapping(GraphQLErrorCode.loginStateMismatch, to: .loginStateMismatch)
    }

    private func mapping(_ code: String, to customerError: BFFCustomerRequestErrorType) -> BFFRequestError {
        guard graphqlErrorCode == code else { return self }

        return BFFRequestError(
            type: .customer(customerError),
            error: error,
            message: errorMessage,
            retryCount: retryCount,
            graphqlErrorCode: graphqlErrorCode,
            graphqlErrorStatus: graphqlErrorStatus
        )
    }
}

private enum GraphQLErrorCode {
    static let invalidCredentials = "ERR_INVALID_CREDENTIALS"
    static let loginStateMismatch = "ERR_LOGIN_STATE_MISMATCH"
    static let unauthenticatedCodes: Set<String> = ["UNAUTHENTICATED", "ERR_UNAUTHENTICATED", "ERR_SESSION_EXPIRED"]
}

/// Values the BFF sends in a GraphQL error's `extensions.status`. Named because the number alone
/// says nothing about which resource was not found — the operation supplies that.
private enum GraphQLErrorStatus {
    static let unauthorized = 401
    static let notFound = 404
}
