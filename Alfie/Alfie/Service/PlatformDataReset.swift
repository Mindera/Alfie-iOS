import Core
import Model

struct PlatformDataReset {
    static let pendingUserDefaultsKey = "com.alfie.platform.data.reset.pending"

    let userDefaults: UserDefaultsProtocol

    func schedule() {
        userDefaults.set(true, for: Self.pendingUserDefaultsKey)
    }

    func runIfScheduled() {
        let isPending: Bool? = userDefaults.value(for: Self.pendingUserDefaultsKey)
        guard isPending == true else {
            return
        }

        userDefaults.remove(for: StorageKey.cartId.rawValue)
        userDefaults.remove(for: StorageKey.wishlistItems.rawValue)
        userDefaults.remove(for: SessionService.storedSignInMarkerUserDefaultsKey)
        userDefaults.remove(for: Self.pendingUserDefaultsKey)
    }
}
