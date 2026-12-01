import ApolloAPI

extension GraphQLOperation {
    static var isQuery: Bool {
        operationType == .query
    }
}
