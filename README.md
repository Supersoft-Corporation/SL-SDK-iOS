# SoftLink iOS SDK

Native iOS SDK for SoftLink deep linking, deferred install attribution, and ad-platform conversion tracking. Counterpart to `softlink_flutter` and the native Android SDK.

- Minimum iOS: **15.0**
- Swift: 5.7+
- Package managers: Swift Package Manager, CocoaPods

## Installation

### Swift Package Manager
```swift
dependencies: [
    .package(url: "https://github.com/supersoft/SL-SDK-iOS.git", from: "0.0.1")
]
```
Or in Xcode: **File → Add Package Dependencies…** → paste the repo URL.

### CocoaPods
```ruby
pod 'SoftLink', :git => 'https://github.com/supersoft/SL-SDK-iOS.git', :tag => '0.0.1'
```
Then `pod install`.

## Setup

### 1. Info.plist
- Add your custom URL scheme under `CFBundleURLTypes` (e.g. `myapp`).
- Add an Associated Domains entitlement (`applinks:yourdomain.com`) if you support universal links.
- Add `NSUserTrackingUsageDescription` if you'll ever call `requestTrackingAuthorization`.

### 2. AppDelegate
```swift
import SoftLink

func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    SoftLink.initialize(apiKey: "sl_your_key") { deepLink in
        guard let deepLink else { return }
        // navigate using deepLink.screen / deepLink.params
    }
    SoftLink.handleLaunch(options: launchOptions)
    return true
}

func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    SoftLink.handleOpenURL(url)
}

func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
    SoftLink.handleUniversalLink(userActivity)
}
```

### 2b. Or SceneDelegate (scene-based apps)
```swift
func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
    SoftLink.initialize(apiKey: "sl_your_key") { deepLink in /* ... */ }
    if let url = connectionOptions.urlContexts.first?.url {
        SoftLink.handleOpenURL(url)
    } else if let activity = connectionOptions.userActivities.first {
        SoftLink.handleUniversalLink(activity)
    } else {
        SoftLink.handleLaunch(options: nil) // triggers the deferred/organic check
    }
}

func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    URLContexts.forEach { SoftLink.handleOpenURL($0.url) }
}

func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    SoftLink.handleUniversalLink(userActivity)
}
```
> Only call `SoftLink.initialize` once, wherever your app actually calls it first (AppDelegate for non-scene apps, SceneDelegate's `willConnectTo` for scene-based apps) — not both.

## Usage

```swift
import SoftLink

// Generate a runtime (dynamic) link
SoftLink.generateReferralLink(screenKey: "PRODUCT_DETAIL", values: ["productCode": "207"], token: "abc12345") { url in
    guard let url else { return }
    // share url
}

// Track a conversion
SoftLink.trackConversion(
    token: deepLink.token,
    eventName: SoftLinkEventName.purchase,
    metadata: SoftLinkConversionMetadata(value: "150", currency: "SAR")
)

// Trigger a custom event
SoftLink.triggerEvent(
    eventKey: "PRODUCT_PURCHASE",
    sequence: 1,
    lastEventKey: "PRODUCT_DETAIL",
    metadata: ["productId": "123", "purchaseDate": "2026-08-28"]
)

// Set user data after login
SoftLink.setUserData(email: "user@example.com", phone: "+1234567890", userData: ["firstName": "Ali"])
```

## App Tracking Transparency

Unlike the Flutter SDK (which never requests ATT itself — it only accepts an `idfa` the host passes in), this SDK **can** request tracking authorization itself:

```swift
// Option A — auto-request right after init (simplest, but prompts immediately at launch)
SoftLink.initialize(apiKey: "sl_your_key", autoRequestTrackingAuthorization: true)

// Option B — request at the right moment in your own UX (recommended by Apple)
SoftLink.requestTrackingAuthorization { granted in
    // granted == true means IDFA is now available and already pushed to the backend
}
```
If you never call either, the SDK still reads whatever IDFA is currently available (no prompt) and uses it opportunistically.

## Link token retention

When a deep link resolves (direct or deferred), the SDK saves its token locally for a duration set **per-app in the SoftLink portal** (fetched automatically on `initialize` via `/api/sdk/config`'s `link_token_retention_hours`). While that window is open, `triggerEvent` automatically attaches the saved token to events even if you don't pass one explicitly — so a purchase event fired minutes or hours after the user opened a link still gets attributed to it.

- Duration `0` (or not set in the portal) = retention disabled; nothing is stored.
- The token is re-saved (timer restarted) every time a new link resolves, or whenever you explicitly pass `linkToken` to `triggerEvent`.
- Expired tokens are cleared automatically the next time they're checked.

This is purely internal bookkeeping — you never read or manage the stored token directly; it's reflected only in `triggerEvent`'s behavior.

## The three trigger types

Every event sent via `triggerEvent` carries a `trigger_type`, decided automatically by whether a token was passed, stored, or absent:

| `trigger_type` | When | How it happens |
|---|---|---|
| `inorganic` | You explicitly passed `linkToken` | `SoftLink.triggerEvent(eventKey: "...", linkToken: deepLink.token)` |
| `indirect-inorganic` | You didn't pass a token, but one is still active from link-token retention (above) | `SoftLink.triggerEvent(eventKey: "...")` within the retention window |
| `organic` | No token passed, and none active | `SoftLink.triggerEvent(eventKey: "...")` with no prior link and no retention |

You don't set this yourself — it's derived in `SoftLink.triggerEvent` from whether `linkToken` was supplied vs. what `SoftLinkLinkToken.active()` returns, then sent to the backend as part of the event payload.

## API reference

| Method | Purpose |
|---|---|
| `SoftLink.initialize(baseUrl:apiKey:idfa:autoRequestTrackingAuthorization:onDeepLink:)` | One-time setup. Call first. |
| `SoftLink.handleLaunch(options:)` | Cold-start URL detection + deferred/organic check. |
| `SoftLink.handleOpenURL(_:)` | Warm-open custom-scheme links. |
| `SoftLink.handleUniversalLink(_:)` | Universal links (cold or warm). |
| `SoftLink.requestTrackingAuthorization(completion:)` | Prompts ATT, refreshes IDFA. |
| `SoftLink.generateReferralLink(screenKey:values:referrerId:token:completion:)` | Runtime (dynamic) link generation, deduped. |
| `SoftLink.trackConversion(token:eventName:metadata:completion:)` | Ad-platform conversion for a resolved link. |
| `SoftLink.triggerEvent(eventKey:linkToken:sequence:lastEventKey:metadata:mode:completion:)` | Custom portal-defined event. |
| `SoftLink.setUserData(email:phone:userData:completion:)` | Hashed user data for ad-platform signal quality. |

## Differences from the Flutter SDK

- **device_id** is always the IDFV, consistently, everywhere (fingerprint, user-data, app-open, deferred-check) — there's no Android-style build-ID bug to work around on iOS, and the SDK doesn't mix IDFA into `device_id` anywhere.
- **ATT** can be requested by the SDK itself (see above) — Flutter never does this.
- **SKAdNetwork** registration is a fresh implementation against the current API — no native Flutter iOS plugin code existed to port.
- No install-referrer equivalent exists on iOS (Android/Play-only concept in both SDKs).

## Project structure
```
Sources/SoftLink/
├── SoftLink.swift              — public facade
├── SoftLinkModels.swift        — SoftLinkDeepLink, SoftLinkEventName, SoftLinkEventsMode, SoftLinkConversionMetadata
├── SoftLinkStorage.swift       — UserDefaults wrapper
├── SoftLinkDeviceInfo.swift    — device_id, fingerprint, device details
├── SoftLinkNativeBridge.swift  — ATT + SKAdNetwork
├── SoftLinkLinkToken.swift     — link-token retention
├── SoftLinkClient.swift        — HTTP + hashing
└── SoftLinkDeepLinkHandler.swift — cold-start / warm-open / deferred logic
```