import Foundation

/// Keeps the last link token for the duration set for this app in the SoftLink portal.
final class SoftLinkLinkToken {
    private static let configLock = NSCondition()
    private static var configDone = true

    /// Starts fetching the per-app duration. Never throws.
    static func refreshConfig(_ client: SoftLinkClient) {
        configLock.lock(); configDone = false; configLock.unlock()
        client.fetchConfig { config in
            defer {
                configLock.lock(); configDone = true; configLock.signal(); configLock.unlock()
            }
            guard let config else { return } // request failed: keep what is cached
            let hours = (config["link_token_retention_hours"] as? NSNumber)?.intValue ?? 0
            SoftLinkStorage.setLinkTokenHours(hours)
            if hours <= 0 { SoftLinkStorage.clearLinkToken() }
        }
    }

    /// Waits for the setting only when it has never been fetched on this
    /// device. Blocking (up to 3s) — call off the main thread.
    private static func hours() -> Int {
        configLock.lock()
        if !configDone { _ = configLock.wait(until: Date().addingTimeInterval(3)) }
        configLock.unlock()
        return SoftLinkStorage.getLinkTokenHours() ?? 0
    }

    /// Saves `token` and restarts the timer. Does nothing when no duration is set.
    static func save(_ token: String?) {
        guard let value = token?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return }
        if hours() <= 0 { return }
        SoftLinkStorage.setLinkToken(value, savedAtMs: Date().timeIntervalSince1970 * 1000)
    }

    /// The saved token while it is inside the duration, otherwise nil (and cleared).
    static func active() -> String? {
        let h = hours()
        guard let token = SoftLinkStorage.getLinkToken(), !token.isEmpty,
              let savedAt = SoftLinkStorage.getLinkTokenSavedAt() else {
            SoftLinkStorage.clearLinkToken()
            return nil
        }
        let ageSeconds = Date().timeIntervalSince1970 - (savedAt / 1000)
        let valid = h > 0 && ageSeconds >= 0 && ageSeconds < Double(h) * 3600
        if !valid { SoftLinkStorage.clearLinkToken(); return nil }
        return token
    }
}