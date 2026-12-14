import Apollo
import BFFGraph
import Foundation
import Model

enum BFFCredential: Equatable {
    case apiKey(String)
    case customerToken(String)

    var value: String {
        switch self {
        case .apiKey(let value), .customerToken(let value):
            return value
        }
    }
}

/// Travels with one operation: names the customer token it must be sent with, if any, and keeps
/// the credential it was last sent with for whoever reads its outcome.
final class RequestAuthorization: RequestContext {
    let customerToken: String?
    private let lock = NSLock()
    private var sent: BFFCredential?

    init(customerToken: String? = nil) {
        self.customerToken = customerToken
    }

    var sentCustomerToken: String? {
        guard case .customerToken(let token) = lock.withLock({ sent }) else {
            return nil
        }
        return token
    }

    func record(sent credential: BFFCredential?) {
        lock.withLock { sent = credential }
    }
}

final class AuthorizationInterceptor: ApolloInterceptor {
    var id: String = UUID().uuidString

    private let credential: () -> BFFCredential?

    init(credential: @escaping () -> BFFCredential?) {
        self.credential = credential
    }

    func interceptAsync<Operation>(
        chain: RequestChain,
        request: HTTPRequest<Operation>,
        response: HTTPResponse<Operation>?,
        completion: @escaping (Result<GraphQLResult<Operation.Data>, Error>) -> Void
    ) where Operation: GraphQLOperation {
        let authorization = request.context as? RequestAuthorization
        let credential = authorization?.customerToken.map(BFFCredential.customerToken) ?? credential()
        authorization?.record(sent: credential)
        if let credential {
            request.addHeader(
                name: BearerAuthorization.headerName,
                value: BearerAuthorization.headerValue(token: credential.value)
            )
        }

        chain.proceedAsync(request: request, response: response, interceptor: self, completion: completion)
    }
}
