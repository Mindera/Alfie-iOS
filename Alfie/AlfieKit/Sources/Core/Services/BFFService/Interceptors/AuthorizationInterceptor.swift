import Apollo
import BFFGraph
import Foundation
import Model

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
