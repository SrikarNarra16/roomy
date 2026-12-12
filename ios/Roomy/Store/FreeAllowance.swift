import Foundation
import Security
import RoomyCore

/// The free 1 GB of cleaning everyone gets before Roomy Pro. It counts the room actually freed by deletes,
/// compressions and Live Photo stills made without Pro, and it lasts for the life of the app, not per day.
enum FreeAllowance {
    /// 1 GB, counted the way iOS shows sizes (1,000,000,000 bytes).
    static let limit: Int64 = 1_000_000_000

    static func left(used: Int64) -> Int64 { max(0, limit - max(0, used)) }

    /// The items from `ids`, in their order, that fit in `left`, and the room they free. An item too big for
    /// what's left is skipped so smaller ones after it can still fit.
    static func fit(_ ids: [String], left: Int64, size: (String) -> Int64) -> (ids: [String], bytes: Int64) {
        var chosen: [String] = []
        var total: Int64 = 0
        for id in ids {
            let s = max(0, size(id))
            if total + s <= left {
                chosen.append(id)
                total += s
            }
        }
        return (chosen, total)
    }

    /// A line like "760 MB of free cleaning left" or "Your free 1 GB is used".
    static func line(left: Int64) -> String {
        left > 0 ? "\(Format.bytes(left)) of free cleaning left" : "Your free \(Format.bytes(limit)) is used"
    }
}

/// Keeps how much of the free allowance is used, in UserDefaults and in the keychain. Keychain items stay
/// when the app is deleted, so reinstalling Roomy doesn't give a fresh 1 GB. Erasing the iPhone or moving to
/// a new one without a backup does reset it; that's accepted.
enum FreeAllowanceStore {
    private static let defaultsKey = "freeCleaningUsed"
    private static let service = "com.srikarnarra.roomy.free"
    private static let account = "used"

    static func load(_ defaults: UserDefaults = .standard) -> Int64 {
        let local = Int64(defaults.integer(forKey: defaultsKey))
        return max(local, readKeychain() ?? 0)
    }

    static func save(_ used: Int64, _ defaults: UserDefaults = .standard) {
        defaults.set(Int(used), forKey: defaultsKey)
        writeKeychain(used)
    }

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    private static func readKeychain() -> Int64? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let text = String(data: data, encoding: .utf8)
        else { return nil }
        return Int64(text)
    }

    private static func writeKeychain(_ used: Int64) {
        let data = Data(String(used).utf8)
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        guard status == errSecItemNotFound else { return }
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }
}
