import Core
import Foundation
import Model

final class ApiEndpointService: NSObject, ApiEndpointServiceProtocol {
    private let apiUrlUserDefaultsKey: String
    private let customApiUrlUserDefaultsKey: String
    private let platformDataUserDefaultsKeys: [String]
    private let userDefaults: UserDefaultsProtocol
    private let closeApp: () -> Void

    static let defaultUserDefaultsKey = "com.alfie.config.api.endpoint"
    static let defaultCustomUrlUserDefaultsKey = "com.alfie.config.api.endpoint.custom"

    private(set) var currentApiEndpoint: ApiEndpointOption

    init(
        userDefaults: UserDefaultsProtocol,
        userDefaultsKey: String = ApiEndpointService.defaultUserDefaultsKey,
        customUrlUserDefaultsKey: String = ApiEndpointService.defaultCustomUrlUserDefaultsKey,
        platformDataUserDefaultsKeys: [String] = [StorageKey.cartId.rawValue, StorageKey.wishlistItems.rawValue],
        usesStoredEndpoint: Bool = true,
        closeApp: @escaping () -> Void
    ) {
        self.userDefaults = userDefaults
        self.apiUrlUserDefaultsKey = userDefaultsKey
        self.customApiUrlUserDefaultsKey = customUrlUserDefaultsKey
        self.platformDataUserDefaultsKeys = platformDataUserDefaultsKeys
        self.closeApp = closeApp
        let storedApiUrl: String? = usesStoredEndpoint ? userDefaults.value(for: userDefaultsKey) : nil
        self.currentApiEndpoint = ApiEndpointOption.option(with: storedApiUrl)
    }

    var lastCustomApiEndpoint: URL? {
        let storedCustomUrl: String? = userDefaults.value(for: customApiUrlUserDefaultsKey)
        return storedCustomUrl.flatMap { URL(string: $0) }
    }

    func saveApiEndpointAndCloseApp(_ option: ApiEndpointOption) {
        log.debug("API endpoint changed to \(option.url.absoluteString), will close the app")
        userDefaults.set(option.url.absoluteString, for: apiUrlUserDefaultsKey)
        if let customUrlToRemember = option.customUrl ?? currentApiEndpoint.customUrl {
            userDefaults.set(customUrlToRemember.absoluteString, for: customApiUrlUserDefaultsKey)
        }
        platformDataUserDefaultsKeys.forEach { userDefaults.remove(for: $0) }
        closeApp()
    }

    func apiEndpoint(for option: ApiEndpointOption) -> URL {
        option.url
    }
}

enum ApiEndpointUrl: String {
    /// Toggle the `dev` environment to point at the legacy Alfie-Mocks server
    /// (`localhost:4000`) instead of the BFF (`localhost:3000`). Useful during the
    /// schema-divergence transition while iOS queries are migrated to the BFF.
    /// Flip in code and rebuild.
    static var useLegacyMockDev = false

    /// Legacy Alfie-Mocks server URL — used as the `dev` URL when `useLegacyMockDev` is `true`.
    static let legacyMockDevUrl = "http://localhost:4000/"

    // Local dev: aligned with the BFF default port. BFFClientService appends `graphql` /
    // `config/webviews` to this base, so it must stay an origin root (trailing slash, no path).
    case dev = "http://localhost:3000/"

    static func url(for option: ApiEndpointOption) -> String {
        // swiftlint:disable vertical_whitespace_between_cases
        switch option {
        case .dev:
            useLegacyMockDev ? legacyMockDevUrl : ApiEndpointUrl.dev.rawValue
        case .custom:
            ApiEndpointUrl.dev.rawValue
        }
        // swiftlint:enable vertical_whitespace_between_cases
    }
}

private extension ApiEndpointOption {
    var url: URL {
        let url: URL? = switch self {
        case .custom(let customUrl):
            if customUrl != nil {
                customUrl
            } else {
                URL(string: ApiEndpointUrl.dev.rawValue)
            }

        default:
            URL(string: ApiEndpointUrl.url(for: self))
        }

        guard let url else {
            let message = "Cannot build API endpoint URL for option \(self.label)"
            log.error(message)
            return URL(fileURLWithPath: "")
        }

        return url
    }

    static func option(with url: String?) -> ApiEndpointOption {
        guard
            let url,
            !url.isEmpty
        else {
            return Self.defaultOption
        }

        return ApiEndpointOption
            .allCases
            .first { $0.url.absoluteString == url && $0 != .custom(url: nil) } ?? .custom(url: URL(string: url))
    }

    static var defaultOption: ApiEndpointOption {
        .dev
    }
}
