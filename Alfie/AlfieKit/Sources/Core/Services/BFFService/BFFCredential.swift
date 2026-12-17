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
