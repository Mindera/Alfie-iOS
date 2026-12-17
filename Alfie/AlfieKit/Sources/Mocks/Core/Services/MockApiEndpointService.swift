import Foundation
import Model

public class MockApiEndpointService: ApiEndpointServiceProtocol {
    public var currentApiEndpoint: ApiEndpointOption = .dev
    public var lastCustomApiEndpoint: URL?

    public var onSaveApiEndpointAndCloseAppCalled: ((ApiEndpointOption) -> Void)?
    public func saveApiEndpointAndCloseApp(_ option: ApiEndpointOption) {
        onSaveApiEndpointAndCloseAppCalled?(option)
    }
    
    public var onApiEndpointForOptionCalled: ((ApiEndpointOption) -> URL)?
    public func apiEndpoint(for option: ApiEndpointOption) -> URL {
        onApiEndpointForOptionCalled?(option) ?? URL(fileURLWithPath: "")
    }
    
    public init(currentApiEndpoint: ApiEndpointOption = .dev, 
                onSaveApiEndpointAndCloseAppCalled: ((ApiEndpointOption) -> Void)? = nil,
                onApiEndpointForOptionCalled: ((ApiEndpointOption) -> URL)? = nil) {
        self.currentApiEndpoint = currentApiEndpoint
        self.onSaveApiEndpointAndCloseAppCalled = onSaveApiEndpointAndCloseAppCalled
        self.onApiEndpointForOptionCalled = onApiEndpointForOptionCalled
    }
}
