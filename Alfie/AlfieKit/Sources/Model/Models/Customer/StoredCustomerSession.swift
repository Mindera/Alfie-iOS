import Foundation

public struct StoredCustomerSession: Codable, Equatable {
    public let token: String
    public let expiresAt: Date
    public let displayName: String

    public init(token: String, expiresAt: Date, displayName: String) {
        self.token = token
        self.expiresAt = expiresAt
        self.displayName = displayName
    }

    public func isExpired(at date: Date) -> Bool {
        expiresAt <= date
    }
}
