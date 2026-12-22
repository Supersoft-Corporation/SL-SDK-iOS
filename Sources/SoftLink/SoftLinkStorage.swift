import Foundation

final class SoftLinkStorage {
    private static let suiteName = "softlink"
    private static let keyLastUri = "last_handled_uri"
    private static let keyDeviceId = "device_id"
    private static let keyLinkToken = "link_token"
    private static let keyLinkTokenSavedAt = "link_token_saved_at"
    private static let keyLinkTokenHours = "link_token_hours"

    private static let defaults: UserDefaults = UserDefaults(suiteName: suiteName) ?? .standard

    static func getLastUri() -> String? { defaults.string(forKey: keyLastUri) }
    static func setLastUri(_ uri: String) { defaults.set(uri, forKey: keyLastUri) }
    static func clearLastUri() { defaults.removeObject(forKey: keyLastUri) }

    static func getDeviceId() -> String? { defaults.string(forKey: keyDeviceId) }
    static func setDeviceId(_ id: String) { defaults.set(id, forKey: keyDeviceId) }

    static func getLinkToken() -> String? { defaults.string(forKey: keyLinkToken) }
    static func getLinkTokenSavedAt() -> Double? { defaults.object(forKey: keyLinkTokenSavedAt) as? Double }

    static func setLinkToken(_ token: String, savedAtMs: Double) {
        defaults.set(token, forKey: keyLinkToken)
        defaults.set(savedAtMs, forKey: keyLinkTokenSavedAt)
    }

    static func clearLinkToken() {
        defaults.removeObject(forKey: keyLinkToken)
        defaults.removeObject(forKey: keyLinkTokenSavedAt)
    }

    /// Per-app duration in hours. nil = never fetched, 0 = not set in the portal.
    static func getLinkTokenHours() -> Int? { defaults.object(forKey: keyLinkTokenHours) as? Int }
    static func setLinkTokenHours(_ hours: Int) { defaults.set(hours, forKey: keyLinkTokenHours) }
}