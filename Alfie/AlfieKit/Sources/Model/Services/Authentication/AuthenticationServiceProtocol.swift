import Combine
import Foundation

public protocol AuthenticationServiceProtocol {
    var isUserSignedIn: Bool { get }
    var isUserSignedInPublisher: AnyPublisher<Bool, Never> { get }
}
