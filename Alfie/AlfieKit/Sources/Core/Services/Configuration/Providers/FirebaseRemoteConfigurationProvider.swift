import AlicerceLogging
import Combine
import FirebaseRemoteConfig
import Foundation
import Model

public final class FirebaseRemoteConfigurationProvider: ConfigurationProviderProtocol {
    public var isReady: Bool { isReadySubject.value }
    public var isReadyPublisher: AnyPublisher<Bool, Never> { isReadySubject.eraseToAnyPublisher() }
    public var configurationUpdatedPublisher: AnyPublisher<Void, Never> {
        configurationUpdatedSubject.eraseToAnyPublisher()
    }

    private let remoteConfig: RemoteConfig
    private let remoteConfigSettings: RemoteConfigSettings
    private let isReadySubject: CurrentValueSubject<Bool, Never> = .init(true)
    private let configurationUpdatedSubject: PassthroughSubject<Void, Never> = .init()

    public init(
        remoteConfig: RemoteConfig = RemoteConfig.remoteConfig(),
        remoteConfigSettings: RemoteConfigSettings = RemoteConfigSettings(),
        minimumFetchInterval: TimeInterval,
        log: Logger
    ) {
        self.remoteConfig = remoteConfig
        self.remoteConfigSettings = remoteConfigSettings
        self.remoteConfigSettings.minimumFetchInterval = minimumFetchInterval

        remoteConfig.configSettings = remoteConfigSettings
        // Activation is queued ahead of every read, so this run sees what the previous run fetched.
        // The fetch below is never activated in this run (ADR 0007).
        remoteConfig.activate(completion: nil)
        remoteConfig.fetch { _, error in
            if let error {
                log.error("Firebase remote configuration fetch failed with error: \(error.localizedDescription)")
            }
        }
    }

    public static func clearCache(bundleIdentifier: String) {
        let suiteName = "group.\(bundleIdentifier).firebase"
        UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        let fileManager = FileManager.default
        if let applicationSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            try? fileManager.removeItem(at: applicationSupport.appendingPathComponent("Google/RemoteConfig"))
        }
    }

    // MARK: - ConfigurationProviderProtocol

    public func bool(for key: ConfigurationKey) -> Bool? {
        let configValue = remoteConfig.configValue(forKey: key.rawValue)
        guard configValue.source == .remote else {
            return nil
        }
        return configValue.boolValue
    }

    public func data(for key: ConfigurationKey) -> Data? {
        let configValue = remoteConfig.configValue(forKey: key.rawValue)
        guard configValue.source == .remote else {
            return nil
        }
        return configValue.dataValue
    }

    public func double(for key: ConfigurationKey) -> Double? {
        let configValue = remoteConfig.configValue(forKey: key.rawValue)
        guard configValue.source == .remote else {
            return nil
        }
        return configValue.numberValue as? Double
    }

    public func int(for key: ConfigurationKey) -> Int? {
        let configValue = remoteConfig.configValue(forKey: key.rawValue)
        guard configValue.source == .remote else {
            return nil
        }
        return configValue.numberValue as? Int
    }

    public func string(for key: ConfigurationKey) -> String? {
        let configValue = remoteConfig.configValue(forKey: key.rawValue)
        guard configValue.source == .remote else {
            return nil
        }
        return configValue.stringValue
    }
}
