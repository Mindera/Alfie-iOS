import AlicerceLogging
import AppFeature
import BrazeKit
import Core
import Foundation
import Model
import os.log
import SharedUI
import UIKit
import Utils
#if DEBUG
import Mocks
#endif

// swiftlint:disable implicitly_unwrapped_optional
private(set) var log: AlicerceLogging.Logger!

// MARK: - AppDelegate

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private enum Constants {
        static let defaultBundleID = "com.mindera.alfie"
        static let consoleLoggerCategory = "console"
        static let closeMessageDuration: TimeInterval = 3
    }

    private(set) static var instance: AppDelegate! = nil
    var serviceProvider: ServiceProviderProtocol!
    // swiftlint:enable implicitly_unwrapped_optional
    static var braze: Braze?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        AppDelegate.instance = self
        if ProcessInfo.isUITest {
            SavedState.clear(
                preservingDefaults: [
                    ApiEndpointService.defaultUserDefaultsKey,
                    ApiEndpointService.defaultCustomUrlUserDefaultsKey,
                    BFFApiKeyService.defaultStorageKey,
                ]
            )
        }
        bootstrap(application: application)
        return true
    }

    // MARK: - Private

    private func bootstrap(application: UIApplication) {
        if ProcessInfo.isSwiftUIPreview || ProcessInfo.isRunningTests {
            #if DEBUG
            serviceProvider = MockServiceProvider()
            Alfie.log = Log.DummyLogger()
            #endif
        } else if ProcessInfo.isUITest {
            Alfie.log = Log.DummyLogger()
            SharedUILogger.set(logger: log)
            serviceProvider = ServiceProvider(isUITest: true, closeApp: AppDelegate.closeApp)
        } else {
            Alfie.log = createLogger()
            CoreBootstrap.bootstrapFirebaseApp(log: log)
            SharedUILogger.set(logger: log)
            serviceProvider = ServiceProvider(isUITest: false, closeApp: AppDelegate.closeApp)
            application.registerForRemoteNotifications()
            serviceProvider.notificationsService.start()
        }
    }

    private static func closeApp() {
        DispatchQueue.main.asyncAfter(deadline: .now() + Constants.closeMessageDuration) {
            exit(0)
        }
    }

    // MARK: - Notifications

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        serviceProvider.notificationsService.application(didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        serviceProvider.notificationsService.application(
            didReceiveRemoteNotification: userInfo,
            completionHandler: completionHandler
        )
    }

    func userNotificationCenter(_ application: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        serviceProvider.notificationsService.userNotificationCenter(
            didReceive: response,
            completionHandler: completionHandler
        )
    }

    func userNotificationCenter(_ notificationCenter: UNUserNotificationCenter, willPresent: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        serviceProvider.notificationsService.userNotificationCenter(
            willPresent: willPresent,
            completionHandler: completionHandler
        )
    }
}

private extension AppDelegate {
    private func createLogger() -> AlicerceLogging.Logger {
        let bundleID = Bundle.main.bundleIdentifier ?? Constants.defaultBundleID
        let logger = Logger(subsystem: bundleID, category: Constants.consoleLoggerCategory)

        return Log.MultiLogger<Log.NoModule, Log.NoMetadataKey>(
            destinations: [
                Log.ConsoleLogDestination(
                    formatter: Log.StringLogItemFormatter { Log.ItemFormat.string },
                    minLevel: .verbose,
                    output: { logger.log(level: $0.osLogType, "\($1, privacy: .public)") }
                )
                .eraseToAnyMetadataLogDestination(),
                FirebaseLogDestination(minLevel: .verbose).eraseToAnyMetadataLogDestination(),
            ]
        )
    }
}

private extension Log.Level {
    var osLogType: OSLogType {
        // swiftlint:disable vertical_whitespace_between_cases
        switch self {
        case .verbose,
             .debug: // swiftlint:disable:this indentation_width
            return .debug
        case .info:
            return .info
        case .warning,
             .error: // swiftlint:disable:this indentation_width
            return .error
        }
        // swiftlint:enable vertical_whitespace_between_cases
    }
}
