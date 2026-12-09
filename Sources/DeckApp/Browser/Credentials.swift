import Foundation
import Security
import DeckProtocol

/// Site password store. Uses Internet password items in the macOS login keychain.
/// Filters by creator code (kSecAttrCreator) so only items Deck created are touched; reading another app's items would trigger an access prompt.
/// A DECK_HOME isolated run uses a different creator code so its items do not mix with the user's.
enum Credentials {
    private static let creator: OSType = DeckProtocol.isolatedHome == nil ? fourCC("DECK") : fourCC("DKTS")
    private static let label = DeckProtocol.isolatedHome == nil ? "Deck" : "Deck (isolated)"

    /// Account names saved for the site, most recently saved first.
    static func accounts(host: String) -> [String] {
        var q = base(host)
        q[kSecMatchLimit as String] = kSecMatchLimitAll
        q[kSecReturnAttributes as String] = true
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let items = out as? [[String: Any]] else { return [] }
        return items
            .sorted { ($0[kSecAttrModificationDate as String] as? Date ?? .distantPast) > ($1[kSecAttrModificationDate as String] as? Date ?? .distantPast) }
            .compactMap { $0[kSecAttrAccount as String] as? String }
    }

    static func password(host: String, user: String) -> String? {
        var q = base(host)
        q[kSecAttrAccount as String] = user
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        q[kSecReturnData as String] = true
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    /// Saves, or changes the password if the same account already exists
    @discardableResult
    static func save(host: String, user: String, password: String) -> Bool {
        var q = base(host)
        q[kSecAttrAccount as String] = user
        let data = Data(password.utf8)
        let status = SecItemUpdate(q as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        q[kSecValueData as String] = data
        q[kSecAttrLabel as String] = "\(host) (\(label))"
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    static func remove(host: String, user: String) {
        var q = base(host)
        q[kSecAttrAccount as String] = user
        SecItemDelete(q as CFDictionary)
    }

    // MARK: Sites never to save

    /// Sites for which saving passwords is never offered. Kept in password-never.json in the Deck data folder.
    @MainActor static func isNeverSaved(_ host: String) -> Bool {
        (Store.load([String].self, "password-never.json") ?? []).contains(SitePermissions.normalize(host))
    }

    @MainActor static func neverSave(_ host: String) {
        var list = Store.load([String].self, "password-never.json") ?? []
        let h = SitePermissions.normalize(host)
        if !list.contains(h) { list.append(h); Store.save(list, "password-never.json") }
    }

    private static func base(_ host: String) -> [String: Any] {
        [kSecClass as String: kSecClassInternetPassword,
         kSecAttrServer as String: SitePermissions.normalize(host),
         kSecAttrCreator as String: creator]
    }

    private static func fourCC(_ s: String) -> OSType {
        s.utf8.reduce(0) { ($0 << 8) | OSType($1) }
    }
}
