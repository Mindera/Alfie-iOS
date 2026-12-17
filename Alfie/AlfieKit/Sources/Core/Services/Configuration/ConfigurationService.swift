import Combine
import Foundation
import Model
import Utils

private enum ConfigurationReleaseType: String {
    case store
    case testflight
}

private enum AppUpdateType {
    case immediate
    case flexible
}

public final class ConfigurationService: ConfigurationServiceProtocol {
    private let providers: [ConfigurationProviderProtocol]
    private let appVersion: Version
    private let isStoreApp: Bool
    private let authenticationService: AuthenticationServiceProtocol?
    private let currentCountry: String

    private let featureAvailabilitySubject: CurrentValueSubject<[ConfigurationKey: Bool], Never> = .init([:])
    public private(set) var featureAvailabilityPublisher: AnyPublisher<[ConfigurationKey: Bool], Never>
    private let providerBecameAvailableSubject: PassthroughSubject<Void, Never> = .init()
    public private(set) var providerBecameAvailablePublisher: AnyPublisher<Void, Never>
    private var subscriptions = Set<AnyCancellable>()
    private var signedInSubscription: AnyCancellable?
    private var configuredValues = [ConfigurationKey: ConfigurationValue?]()
    private let configuredValuesLock = NSLock()

    public init(
        providers: [ConfigurationProviderProtocol],
        authenticationService: AuthenticationServiceProtocol?,
        country: String,
        appVersion: String = Bundle.main.appVersion,
        isStoreApp: Bool = ReleaseConfigurator.appConfiguration == .appStore
    ) {
        self.providers = providers
        self.authenticationService = authenticationService
        self.currentCountry = country
        self.isStoreApp = isStoreApp
        self.appVersion = Version(appVersion)
        self.featureAvailabilityPublisher = featureAvailabilitySubject.eraseToAnyPublisher()
        self.providerBecameAvailablePublisher = providerBecameAvailableSubject.eraseToAnyPublisher()

        resolveFeatureAvailability()

        Publishers.MergeMany(self.providers.map { $0.isReadyPublisher })
            .filter { $0 }
            .sink { [weak self] _ in
                self?.providerBecameAvailableSubject.send()
            }
            .store(in: &subscriptions)

        signedInSubscription = authenticationService?.isUserSignedInPublisher
            .dropFirst()
            .sink { [weak self] _ in
                self?.resolveFeatureAvailability()
            }
    }

    // MARK: - ConfigurationServiceProtocol

    public func isFeatureEnabled(_ key: ConfigurationKey) -> Bool {
        featureAvailabilitySubject.value[key] ?? checkFeatureAvailability(key: key)
    }

    // MARK: - App Update

    public var isForceAppUpdateAvailable: Bool {
        guard let forceAppUpdateInfo else {
            return false
        }
        return appVersion < forceAppUpdateInfo.minimumAppVersion
    }

    public var forceAppUpdateInfo: AppUpdateInfo? {
        appUpdateInfo(type: .immediate)
    }

    public var isSoftAppUpdateAvailable: Bool {
        guard let softAppUpdateInfo else {
            return false
        }
        return appVersion < softAppUpdateInfo.minimumAppVersion
    }

    public var softAppUpdateInfo: AppUpdateInfo? {
        appUpdateInfo(type: .flexible)
    }
}

// MARK: - Private Helper Methods

extension ConfigurationService {
    private func resolveFeatureAvailability() {
        var values = [ConfigurationKey: Bool]()

        ConfigurationKey.allCases.forEach { key in
            values[key] = checkFeatureAvailability(key: key)
        }

        featureAvailabilitySubject.value = values
    }

    private func checkFeatureAvailability(key: ConfigurationKey) -> Bool {
        guard let configValue = configuredValue(for: key) else {
            return key.defaultAvailabilityValue
        }

        if let boolValue = configValue.boolValue {
            return boolValue
        } else if let versionsValue = configValue.versionsValue {
            return checkAvailability(using: versionsValue) ?? key.defaultAvailabilityValue
        } else if key == .appUpdate && configValue.appUpdate != nil {
            return false
        } else {
            assertionFailure("Unexpected empty config value")
            return key.defaultAvailabilityValue
        }
    }

    private func configuredValue(for key: ConfigurationKey) -> ConfigurationValue? {
        configuredValuesLock.withLock {
            if let configuredValue = configuredValues[key] {
                return configuredValue
            }

            let configuredValue = providerValue(for: key).flatMap { ConfigurationValue(rawValue: $0) }
            configuredValues.updateValue(configuredValue, forKey: key)
            return configuredValue
        }
    }

    private func appUpdateInfo(type: AppUpdateType) -> AppUpdateInfo? {
        guard
            let rawValue = providerValue(for: .appUpdate),
            let appUpdate = ConfigurationValue(rawValue: rawValue)?.appUpdate,
            let configuration: ConfigurationAppUpdateInfo = switch type {
            // swiftlint:disable vertical_whitespace_between_cases
            case .immediate:
                appUpdate.requirements.immediate
            case .flexible:
                appUpdate.requirements.flexible
            // swiftlint:enable vertical_whitespace_between_cases
            } else {
                return nil
            }

        let redirectUrl = URL(string: appUpdate.url)
        return .init(configuration: configuration, url: redirectUrl)
    }

    private func providerValue(for key: ConfigurationKey) -> Any? {
        for provider in providers where provider.isReady {
            if let value = provider.data(for: key), !value.isEmpty {
                return value
            } else if let value = provider.bool(for: key) {
                return value
            }
        }

        return nil
    }

    private func checkAvailability(using versions: ConfigurationVersions) -> Bool? {
        // Can't continue without an authentication service to check if the user is guest
        guard let authenticationService else {
            return nil
        }

        let isRegistered = authenticationService.isUserSignedIn
        let orderedVersions = versions.versions.sorted { lhs, rhs in
            lhs.minimumAppVersion > rhs.minimumAppVersion
        }

        // Only check config versions for which our app version is >=
        for version in orderedVersions where appVersion >= version.minimumAppVersion {
            if isRegistered {
                // If the feature is disabled for registered users and we're registered, return false, no need to check anything else
                guard version.registeredUsersConfig.available else {
                    return false
                }

                let checkCountry = checkCountry(version.registeredUsersConfig.countryCodes)
                let checkReleaseType = checkReleaseType(version.registeredUsersConfig.releaseTypes)

                return checkCountry && checkReleaseType
            } else {
                // If the feature is disabled for guest users and we're a guest user, return false, no need to check anything else
                guard version.guestUsersConfig.available else {
                    return false
                }

                let checkCountry = checkCountry(version.guestUsersConfig.countryCodes)
                let checkReleaseType = checkReleaseType(version.guestUsersConfig.releaseTypes)

                return checkCountry && checkReleaseType
            }
        }

        // No config for this app version
        return nil
    }

    private func checkCountry(_ countries: [String]) -> Bool {
        guard !countries.isEmpty else {
            return true
        }

        return countries.contains { $0.lowercased() == currentCountry.lowercased() }
    }

    private func checkReleaseType(_ releaseTypes: [String]) -> Bool {
        guard !releaseTypes.isEmpty else {
            return true
        }

        let storeReleaseType = ConfigurationReleaseType.store.rawValue
        let testflightReleaseType = ConfigurationReleaseType.testflight.rawValue
        let expectedReleaseType = isStoreApp ? storeReleaseType : testflightReleaseType

        return releaseTypes.contains { $0.caseInsensitiveCompare(expectedReleaseType) == .orderedSame }
    }
}
