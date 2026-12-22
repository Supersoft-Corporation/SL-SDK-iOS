import Foundation
import UIKit

final class SoftLinkDeviceInfo {

    /// IDFV, cached in storage. Used everywhere device_id is needed
    /// (fingerprinting, user-data, app-open, deferred-check) — iOS doesn't
    /// have Android's build-ID bug, so there's nothing to work around here.
    /// `idfa` (supplied or requested via ATT) is always a SEPARATE value,
    /// never substituted in as device_id.
    static func getDeviceId() -> String {
        if let cached = SoftLinkStorage.getDeviceId(), !cached.isEmpty {
            return cached
        }
        let id = UIDevice.current.identifierForVendor?.uuidString ?? ""
        if !id.isEmpty { SoftLinkStorage.setDeviceId(id) }
        return id
    }

    static func getDeviceFingerprint() -> [String: String] {
        [
            "platform": "ios",
            "model": UIDevice.current.model, // generic ("iPhone"/"iPad") — matches Flutter's device_info_plus `model`
            "os_version": UIDevice.current.systemVersion,
            "device_id": getDeviceId(),
        ]
    }

    static func getDeviceDetails() -> [String: Any] {
        var details: [String: Any] = [:]
        let bounds = UIScreen.main.bounds
        // UIKit points == device-independent pixels, matching Flutter's
        // physicalSize/devicePixelRatio ("logical pixels").
        details["screen_width"] = Int(bounds.width.rounded())
        details["screen_height"] = Int(bounds.height.rounded())
        details["platform"] = "ios"
        details["os_version"] = UIDevice.current.systemVersion
        details["device_model"] = deviceModelIdentifier() // specific, e.g. "iPhone15,2"
        details["locale"] = Locale.current.identifier
        let osUnderscored = UIDevice.current.systemVersion.replacingOccurrences(of: ".", with: "_")
        let isIpad = UIDevice.current.userInterfaceIdiom == .pad
        details["user_agent"] = isIpad
            ? "Mozilla/5.0 (iPad; CPU OS \(osUnderscored) like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"
            : "Mozilla/5.0 (iPhone; CPU iPhone OS \(osUnderscored) like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"
        return details
    }

    /// Real identifier (e.g. "iPhone15,2"); falls back to the generic model
    /// name on simulators — mirrors the Flutter SDK's getDeviceDetails.
    private static func deviceModelIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
        return (machine.hasPrefix("iPhone") || machine.hasPrefix("iPad")) ? machine : UIDevice.current.model
    }
}