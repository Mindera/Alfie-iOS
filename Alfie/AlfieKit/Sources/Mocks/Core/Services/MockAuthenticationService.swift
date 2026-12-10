import Combine
import Model

public class MockAuthenticationService: AuthenticationServiceProtocol {
    private let isUserSignedInSubject = CurrentValueSubject<Bool, Never>(false)

    public var isUserSignedIn: Bool {
        get { isUserSignedInSubject.value }
        set { isUserSignedInSubject.send(newValue) }
    }
    public var isUserSignedInPublisher: AnyPublisher<Bool, Never> { isUserSignedInSubject.eraseToAnyPublisher() }

    public init() { }
}
