import Apollo
import BFFGraph
import Foundation
import Model

final class AuthorizationInterceptor: ApolloInterceptor {
    var id: String = UUID().uuidString

    private let credential: () -> String?

    init(credential: @escaping () -> String?) {
        self.credential = credential
    }

    func interceptAsync<Operation>(
        chain: RequestChain,
        request: HTTPRequest<Operation>,
        response: HTTPResponse<Operation>?,
        completion: @escaping (Result<GraphQLResult<Operation.Data>, Error>) -> Void
    ) where Operation: GraphQLOperation {
        if let credential = credential() {
            request.addHeader(
                name: BearerAuthorization.headerName,
                value: BearerAuthorization.headerValue(token: credential)
            )
        }

        chain.proceedAsync(request: request, response: response, interceptor: self, completion: completion)
    }
}
