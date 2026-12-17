import Foundation

public struct Customer: Equatable {
    public let email: String
    public let firstName: String?

    public init(email: String, firstName: String?) {
        self.email = email
        self.firstName = firstName
    }

    public var displayName: String {
        guard let firstName, !firstName.trimmingCharacters(in: .whitespaces).isEmpty else {
            return email
        }
        return firstName
    }
}
