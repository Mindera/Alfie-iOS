import Model

struct PlatformDataReset {
    static let pendingUserDefaultsKey = "com.alfie.platform.data.reset.pending"

    let userDefaults: UserDefaultsProtocol

    func schedule() {
        userDefaults.set(true, for: Self.pendingUserDefaultsKey)
    }

    func runIfScheduled(resetting installIdentity: InstallIdentityProtocol) {
        let isPending: Bool? = userDefaults.value(for: Self.pendingUserDefaultsKey)
        guard isPending == true else {
            return
        }

        userDefaults.remove(for: StorageKey.cartId.rawValue)
        userDefaults.remove(for: StorageKey.wishlistItems.rawValue)
        guard (try? installIdentity.reset()) != nil else {
            return
        }
        userDefaults.remove(for: Self.pendingUserDefaultsKey)
    }
}
