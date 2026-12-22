import Foundation
import UIKit

/// Main entry point for the SoftLink iOS SDK.
///
/// Call `SoftLink.initialize` once at app startup, then forward your app's
/// deep-link delegate callbacks — see the doc comment on each `handle...` method.
public final class SoftLink {
    private static var instance: SoftLink?

    private let client: SoftLinkClient
    private let handler: SoftLinkDeepLinkHandler
    private var idfa: String?

    private init(client: SoftLinkClient, handler: SoftLinkDeepLinkHandler, idfa: String?) {
        self.client = client
        self.handler = handler
        self.idfa = idfa
    }

    /// Initializes the SDK. Must be called before any other SoftLink method,
    /// from `application(_:didFinishLaunchingWithOptions:)`.
    ///
    /// - idfa: Pass this if your app already manages its own ATT flow and
    ///   has an IDFA ready. If omitted, the SDK reads whatever IDFA is
    ///   currently available (no prompt).
    /// - autoRequestTrackingAuthorization: If true, the SDK calls
    ///   `ATTrackingManager.requestTrackingAuthorization` itself right after
    ///   init. Default `false` — call `SoftLink.requestTrackingAuthorization`
    ///   yourself at the right UX moment instead (Apple recommends not
    ///   prompting immediately at launch).
    public static func initialize(
        baseUrl: String = "https://api.supersoftlink.com",
        apiKey: String,
        idfa: String? = nil,
        autoRequestTrackingAuthorization: Bool = false,
        onDeepLink: OnSoftLinkDeepLink? = nil
    ) {
        let client = SoftLinkClient(baseUrl: baseUrl, apiKey: apiKey)
        SoftLinkLinkToken.refreshConfig(client)
        let handler = SoftLinkDeepLinkHandler(client: client, onDeepLink: onDeepLink, idfa: idfa)
        let sdk = SoftLink(client: client, handler: handler, idfa: SoftLinkClient.cleanMaid(idfa))
        instance = sdk

        if autoRequestTrackingAuthorization {
            SoftLinkNativeBridge.requestTrackingAuthorization { resolvedIdfa in
                sdk.idfa = resolvedIdfa
                sdk.pushUserData(maidOverride: resolvedIdfa)
            }
        }
        sdk.reportAppOpen()
    }

    /// Call from `application(_:didFinishLaunchingWithOptions:)`, passing the
    /// `launchOptions` you were given. Must be called after `initialize`.
    public static func handleLaunch(options: [UIApplication.LaunchOptionsKey: Any]?) {
        guard let instance else { assertionFailure("SoftLink not initialized. Call SoftLink.initialize() first."); return }
        instance.handler.handleLaunch(options: options)
    }

    /// Call from `application(_:open:options:)`, or for scene-based apps
    /// `scene(_:openURLContexts:)` (per context's `url`).
    @discardableResult
    public static func handleOpenURL(_ url: URL) -> Bool {
        guard let instance else { assertionFailure("SoftLink not initialized. Call SoftLink.initialize() first."); return false }
        return instance.handler.handleOpenURL(url)
    }

    /// Call from `application(_:continue:restorationHandler:)`, or for
    /// scene-based apps `scene(_:continue:)`.
    @discardableResult
    public static func handleUniversalLink(_ userActivity: NSUserActivity) -> Bool {
        guard let instance else { assertionFailure("SoftLink not initialized. Call SoftLink.initialize() first."); return false }
        return instance.handler.handleUniversalLink(userActivity)
    }

    /// Requests ATT authorization and, if granted, starts using the
    /// resulting IDFA for attribution and ad-platform signals. Safe to call
    /// even if the user already decided — iOS just returns the existing
    /// status without re-prompting.
    public static func requestTrackingAuthorization(completion: ((Bool) -> Void)? = nil) {
        guard let instance else { assertionFailure("SoftLink not initialized. Call SoftLink.initialize() first."); completion?(false); return }
        SoftLinkNativeBridge.requestTrackingAuthorization { idfa in
            instance.idfa = idfa
            instance.pushUserData(maidOverride: idfa)
            completion?(idfa != nil)
        }
    }

    /// Generates a shareable referral/deep link at runtime. Same values
    /// always return the same URL (deduplication).
    public static func generateReferralLink(screenKey: String, values: [String: String], referrerId: String? = nil, token: String? = nil, completion: @escaping (String?) -> Void) {
        guard let instance else { assertionFailure("SoftLink not initialized. Call SoftLink.initialize() first."); completion(nil); return }
        instance.client.generateReferralLink(screenKey: screenKey, values: values, referrerId: referrerId, token: token, completion: completion)
    }

    /// Tracks a conversion event for a deep link.
    public static func trackConversion(token: String, eventName: String, metadata: SoftLinkConversionMetadata? = nil, completion: ((Bool) -> Void)? = nil) {
        guard let instance else { assertionFailure("SoftLink not initialized. Call SoftLink.initialize() first."); completion?(false); return }
        instance.client.trackConversion(token: token, eventName: eventName, metadata: metadata) { completion?($0) }
    }

    /// Triggers a custom event defined in the SoftLink portal.
    ///
    /// - linkToken: If you pass one, the SDK also stores it, replacing any
    ///   token saved before. If you don't, the SDK adds the last saved
    ///   token while it is inside the duration set for this app in the
    ///   portal. With neither, no token is sent.
    /// - mode: Pass `.test` to record this as a QA/test action instead of
    ///   real activity. Omit (or pass `.live`) for real activity.
    ///
    /// Every event also carries a `trigger_type`: `inorganic` when you
    /// passed a token, `indirect-inorganic` when the SDK added the stored
    /// token, and `organic` when there is no token.
    public static func triggerEvent(eventKey: String, linkToken: String? = nil, sequence: Int? = nil, lastEventKey: String? = nil, metadata: [String: Any]? = nil, mode: SoftLinkEventsMode? = nil, completion: ((Bool) -> Void)? = nil) {
        guard let instance else { assertionFailure("SoftLink not initialized. Call SoftLink.initialize() first."); completion?(false); return }
        DispatchQueue.global().async {
            let passed = linkToken?.trimmingCharacters(in: .whitespacesAndNewlines)
            var token: String?
            let triggerType: String
            if let passed, !passed.isEmpty {
                token = passed
                triggerType = SoftLinkTriggerType.appToken
                SoftLinkLinkToken.save(passed)
            } else {
                token = SoftLinkLinkToken.active()
                triggerType = token != nil ? SoftLinkTriggerType.storedToken : SoftLinkTriggerType.noToken
            }
            instance.client.triggerEvent(eventKey: eventKey, triggerType: triggerType, linkToken: token, sequence: sequence, lastEventKey: lastEventKey, metadata: metadata, mode: mode) { ok in
                DispatchQueue.main.async { completion?(ok) }
            }
        }
    }

    /// Sets user data for improved ad-platform signal quality. Call after
    /// login. Email, phone and the known `userData` keys (`firstName`,
    /// `lastName`, `city`, `state`, `zip`, `country`, `gender`, `dob`) are
    /// SHA-256 hashed before sending. Other keys are sent as-is.
    ///
    /// The advertising ID (IDFA) is read by the SDK itself — same as `maid`
    /// on the Android SDK.
    public static func setUserData(email: String? = nil, phone: String? = nil, userData: [String: Any]? = nil, completion: ((Bool) -> Void)? = nil) {
        guard let instance else { assertionFailure("SoftLink not initialized. Call SoftLink.initialize() first."); completion?(false); return }
        let deviceId = SoftLinkDeviceInfo.getDeviceId()
        let maid = instance.idfa ?? SoftLinkNativeBridge.currentIDFA()
        instance.client.setUserData(email: email, phone: phone, maid: maid, userData: userData, deviceId: deviceId) { completion?($0) }
    }

    private func reportAppOpen() {
        let deviceId = SoftLinkDeviceInfo.getDeviceId()
        let details = SoftLinkDeviceInfo.getDeviceDetails()
        client.reportAppOpen(
            deviceId: deviceId,
            platform: details["platform"] as? String ?? "ios",
            osVersion: details["os_version"] as? String,
            deviceModel: details["device_model"] as? String,
            deviceBrand: nil, // no meaningful "brand" on iOS — matches Flutter
            userAgent: details["user_agent"] as? String,
            screenWidth: details["screen_width"] as? Int,
            screenHeight: details["screen_height"] as? Int,
            locale: details["locale"] as? String
        ) { _ in }
    }

    private func pushUserData(maidOverride: String?) {
        client.setUserData(email: nil, phone: nil, maid: maidOverride, userData: nil, deviceId: SoftLinkDeviceInfo.getDeviceId()) { _ in }
    }
}