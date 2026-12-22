import Foundation
import AdSupport
import AppTrackingTransparency
import StoreKit

/// iOS-specific platform integrations: SKAdNetwork registration and ATT/IDFA.
///
/// Unlike the Flutter SDK (never calls ATT itself, only accepts an `idfa`
/// the host passes in), this SDK can request tracking authorization itself.
/// Reading the current IDFA never prompts — only `requestTrackingAuthorization` does.
final class SoftLinkNativeBridge {

    /// Registers the app for SKAdNetwork attribution. Safe to call more than
    /// once; iOS no-ops after the first successful registration per install.
    static func registerSKAdNetwork() {
        SKAdNetwork.registerAppForAdNetworkAttribution()
    }

    /// Current advertising identifier, without prompting. nil if tracking
    /// isn't authorized or the identifier is zeroed out.
    static func currentIDFA() -> String? {
        guard ATTrackingManager.trackingAuthorizationStatus == .authorized else { return nil }
        return SoftLinkClient.cleanMaid(ASIdentifierManager.shared().advertisingIdentifier.uuidString)
    }

    /// Requests ATT authorization and returns the resulting IDFA (nil if
    /// denied/restricted/unavailable). Call only while the app is active —
    /// iOS silently no-ops otherwise. Calling again after the user already
    /// decided just returns the existing status without re-prompting.
    static func requestTrackingAuthorization(completion: @escaping (String?) -> Void) {
        ATTrackingManager.requestTrackingAuthorization { status in
            DispatchQueue.main.async {
                completion(status == .authorized ? currentIDFA() : nil)
            }
        }
    }
}