import Foundation

/// Callback type for handling resolved deep links.
public typealias OnSoftLinkDeepLink = (SoftLinkDeepLink?) -> Void

/// Represents a resolved deep link from SoftLink.
public struct SoftLinkDeepLink {
    public let token: String
    public let screen: String
    public let params: [String: Any]
    public let linkType: String

    public init(token: String, screen: String, params: [String: Any], linkType: String) {
        self.token = token
        self.screen = screen
        self.params = params
        self.linkType = linkType
    }

    static func fromJSON(_ json: [String: Any]) -> SoftLinkDeepLink {
        SoftLinkDeepLink(
            token: json["token"] as? String ?? "",
            screen: json["screen"] as? String ?? "",
            params: json["params"] as? [String: Any] ?? [:],
            linkType: json["link_type"] as? String ?? "static"
        )
    }
}

/// Standard conversion event names for SoftLink tracking.
public enum SoftLinkEventName {
    public static let purchase = "Purchase"
    public static let booking = "Booking"
    public static let registration = "Registration"
    public static let subscription = "Subscription"
    public static let lead = "Lead"
    public static let addToCart = "AddToCart"
    public static let checkout = "Checkout"
    public static let download = "Download"
    public static let signUp = "SignUp"
    public static let login = "Login"
    public static let search = "Search"
    public static let viewContent = "ViewContent"
    public static let custom = "Custom"
}

/// Marks an event trigger as real (`.live`, default) or a QA/test action
/// (`.test`). Test-mode triggers are excluded from live analytics, don't
/// count against the trigger quota, and are auto-deleted after 3 days
/// (capped at the last 100 per event). Omit to record as `.live`.
public enum SoftLinkEventsMode {
    case test
    case live
}

/// Values sent as `trigger_type` with every event.
enum SoftLinkTriggerType {
    static let appToken = "inorganic"               // the app passed the token
    static let storedToken = "indirect-inorganic"    // SDK added the stored token
    static let noToken = "organic"                   // no token from the app or the SDK
}

public struct SoftLinkConversionMetadata {
    public let value: String?        // monetary value e.g. "150"
    public let currency: String?     // ISO 4217 e.g. "SAR", "USD"
    public let contentId: String?    // product/item ID
    public let contentName: String?  // product/item name
    public let contentType: String?  // type e.g. "CarWash", "DoctorSlot"
    public let quantity: String?     // number of items
    public let orderId: String?      // order/booking ID
    public let extra: [String: String]? // any custom fields

    public init(
        value: String? = nil,
        currency: String? = nil,
        contentId: String? = nil,
        contentName: String? = nil,
        contentType: String? = nil,
        quantity: String? = nil,
        orderId: String? = nil,
        extra: [String: String]? = nil
    ) {
        self.value = value
        self.currency = currency
        self.contentId = contentId
        self.contentName = contentName
        self.contentType = contentType
        self.quantity = quantity
        self.orderId = orderId
        self.extra = extra
    }

    func toMap() -> [String: Any] {
        var map: [String: Any] = [:]
        if let value { map["value"] = value }
        if let currency { map["currency"] = currency }
        if let contentId { map["content_id"] = contentId }
        if let contentName { map["content_name"] = contentName }
        if let contentType { map["content_type"] = contentType }
        if let quantity { map["quantity"] = quantity }
        if let orderId { map["order_id"] = orderId }
        if let extra { for (k, v) in extra { map[k] = v } }
        return map
    }
}