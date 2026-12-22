import Foundation
import UIKit

final class SoftLinkDeepLinkHandler {
    private let client: SoftLinkClient
    private let onDeepLink: OnSoftLinkDeepLink?
    private var resolvedIDFA: String?

    private var processingToken: String?
    private var lastHandledTime: Date?
    private var lastHandledToken: String?
    private var pendingOrganicCheck: DispatchWorkItem?

    init(client: SoftLinkClient, onDeepLink: OnSoftLinkDeepLink?, idfa: String?) {
        self.client = client
        self.onDeepLink = onDeepLink
        self.resolvedIDFA = SoftLinkClient.cleanMaid(idfa)
    }

    /// Call from `application(_:didFinishLaunchingWithOptions:)` with the
    /// `launchOptions` you were given. A custom-scheme cold launch is in
    /// `launchOptions` synchronously. A universal-link cold launch is NOT —
    /// iOS delivers it moments later via `handleUniversalLink`. So: if
    /// `launchOptions` has no URL, this schedules a short (300ms),
    /// cancellable fallback that treats the launch as organic and runs the
    /// deferred-install check — cancelled automatically if a universal link
    /// arrives first.
    func handleLaunch(options: [UIApplication.LaunchOptionsKey: Any]?) {
        if let url = options?[.url] as? URL {
            handleOpenURL(url)
            return
        }
        let work = DispatchWorkItem { [weak self] in self?.checkDeferred() }
        pendingOrganicCheck = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    /// Call from `application(_:open:options:)` or `scene(_:openURLContexts:)`.
    @discardableResult
    func handleOpenURL(_ url: URL) -> Bool {
        cancelPendingOrganicCheck()
        handleUri(url)
        return true
    }

    /// Call from `application(_:continue:restorationHandler:)` or `scene(_:continue:)`.
    @discardableResult
    func handleUniversalLink(_ userActivity: NSUserActivity) -> Bool {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL else { return false }
        cancelPendingOrganicCheck()
        handleUri(url)
        return true
    }

    private func cancelPendingOrganicCheck() {
        pendingOrganicCheck?.cancel()
        pendingOrganicCheck = nil
    }

    private func handleUri(_ uri: URL) {
        let token = uri.lastPathComponent
        guard !token.isEmpty, token != "/" else { return }

        // Deduplicate — ignore same token within 2 seconds
        let now = Date()
        if lastHandledToken == token, let last = lastHandledTime, now.timeIntervalSince(last) < 2 { return }
        lastHandledToken = token
        lastHandledTime = now

        if processingToken == token { return }
        processingToken = token

        let utmSource = URLComponents(url: uri, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "utm_source" })?.value ?? ""

        client.resolveToken(token, utmSource: utmSource) { [weak self] deepLink in
            defer { self?.processingToken = nil }
            if let deepLink {
                SoftLinkLinkToken.save(deepLink.token)
                self?.onDeepLink?(deepLink)
            } else {
                self?.onDeepLink?(nil)
            }
        }
    }

    private func checkDeferred() {
        SoftLinkNativeBridge.registerSKAdNetwork()

        // device_id is ALWAYS the IDFV here and everywhere else — never the
        // IDFA — per the "build it correctly" decision (no Flutter iOS bug
        // to replicate).
        let deviceId = SoftLinkDeviceInfo.getDeviceId()
        let maid = resolvedIDFA ?? SoftLinkNativeBridge.currentIDFA()

        if !deviceId.isEmpty {
            client.updateFingerprintDeviceId(deviceId: deviceId, referrer: nil, maid: maid)
        }

        // No install-referrer equivalent on iOS (Android-only, same as Flutter).
        client.resolveDeferred(referrer: nil, deviceId: deviceId) { [weak self] deepLink in
            if let deepLink {
                SoftLinkLinkToken.save(deepLink.token)
                self?.onDeepLink?(deepLink)
            } else {
                self?.onDeepLink?(nil)
            }
        }
    }
}