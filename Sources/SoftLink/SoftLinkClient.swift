import Foundation
import CryptoKit

final class SoftLinkClient {
    let baseUrl: String
    let apiKey: String
    private let session = URLSession.shared

    init(baseUrl: String, apiKey: String) {
        self.baseUrl = baseUrl
        self.apiKey = apiKey
    }

    func resolveToken(_ token: String, utmSource: String?, completion: @escaping (SoftLinkDeepLink?) -> Void) {
        var components = URLComponents(string: "\(baseUrl)/api/links/token/\(token)")
        var items = SoftLinkDeviceInfo.getDeviceFingerprint().map { URLQueryItem(name: $0.key, value: $0.value) }
        if let utmSource, !utmSource.isEmpty { items.append(URLQueryItem(name: "utm_source", value: utmSource)) }
        components?.queryItems = items
        guard let url = components?.url else { completion(nil); return }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        session.dataTask(with: request) { data, response, _ in
            guard let data, let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  json["found"] as? Bool == true else { completion(nil); return }
            completion(SoftLinkDeepLink.fromJSON(json))
        }.resume()
    }

    func resolveDeferred(referrer: String?, deviceId: String?, completion: @escaping (SoftLinkDeepLink?) -> Void) {
        var components = URLComponents(string: "\(baseUrl)/api/links/resolve")
        var items = SoftLinkDeviceInfo.getDeviceFingerprint().map { URLQueryItem(name: $0.key, value: $0.value) }
        if let referrer { items.append(URLQueryItem(name: "referrer", value: referrer)) }
        if let deviceId, !deviceId.isEmpty { items.append(URLQueryItem(name: "device_id", value: deviceId)) }
        components?.queryItems = items
        guard let url = components?.url else { completion(nil); return }
        let request = URLRequest(url: url, timeoutInterval: 10)
        session.dataTask(with: request) { data, response, _ in
            guard let data, let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  json["found"] as? Bool == true else { completion(nil); return }
            completion(SoftLinkDeepLink.fromJSON(json))
        }.resume()
    }

    func updateFingerprintDeviceId(deviceId: String, referrer: String?, maid: String?) {
        guard let url = URL(string: "\(baseUrl)/api/links/fingerprint/update") else { return }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: Any] = ["device_id": deviceId]
        if let referrer { body["referrer"] = referrer }
        if let maid { body["maid"] = maid }
        for (k, v) in SoftLinkDeviceInfo.getDeviceDetails() { body[k] = v }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        session.dataTask(with: request) { _, _, _ in }.resume()
    }

    func generateReferralLink(screenKey: String, values: [String: String], referrerId: String?, token: String?, completion: @escaping (String?) -> Void) {
        let urlString = token != nil ? "\(baseUrl)/api/runtime/link?token=\(token!)" : "\(baseUrl)/api/runtime/link"
        guard let url = URL(string: urlString) else { completion(nil); return }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        var finalValues = values
        if let referrerId { finalValues["ref"] = referrerId }
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["screen": screenKey, "values": finalValues])
        session.dataTask(with: request) { data, response, _ in
            guard let data, let http = response as? HTTPURLResponse, (200...201).contains(http.statusCode),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { completion(nil); return }
            completion(json["url"] as? String)
        }.resume()
    }

    func setUserData(email: String?, phone: String?, maid: String?, userData: [String: Any]?, deviceId: String, completion: @escaping (Bool) -> Void) {
        guard let url = URL(string: "\(baseUrl)/api/links/user-data") else { completion(false); return }
        var hashedEmail: String?
        var hashedPhone: String?
        if let email, !email.isEmpty {
            hashedEmail = Self.sha256(email.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let phone, !phone.isEmpty {
            // Ad platforms expect digits only, with country code (no '+', spaces or dashes)
            var normalized = phone.filter(\.isNumber)
            if normalized.hasPrefix("00") { normalized.removeFirst(2) }
            if !normalized.isEmpty { hashedPhone = Self.sha256(normalized) }
        }
        let extra = Self.buildUserData(userData)
        var body: [String: Any] = ["device_id": deviceId]
        if let hashedEmail { body["hashed_email"] = hashedEmail }
        if let hashedPhone { body["hashed_phone"] = hashedPhone }
        if let maid { body["maid"] = maid }
        if !extra.isEmpty { body["user_data"] = extra }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        session.dataTask(with: request) { _, response, _ in
            completion((response as? HTTPURLResponse).map { (200...201).contains($0.statusCode) } ?? false)
        }.resume()
    }

    func reportAppOpen(deviceId: String, platform: String, osVersion: String?, deviceModel: String?, deviceBrand: String?, userAgent: String?, screenWidth: Int?, screenHeight: Int?, locale: String?, completion: @escaping (Bool) -> Void) {
        guard let url = URL(string: "\(baseUrl)/api/links/app-open") else { completion(false); return }
        var body: [String: Any] = ["device_id": deviceId, "platform": platform]
        if let osVersion { body["os_version"] = osVersion }
        if let deviceModel { body["device_model"] = deviceModel }
        if let deviceBrand { body["device_brand"] = deviceBrand }
        if let userAgent { body["user_agent"] = userAgent }
        if let screenWidth { body["screen_width"] = screenWidth }
        if let screenHeight { body["screen_height"] = screenHeight }
        if let locale { body["locale"] = locale }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        session.dataTask(with: request) { _, response, _ in
            completion((response as? HTTPURLResponse).map { (200...201).contains($0.statusCode) } ?? false)
        }.resume()
    }

    /// Per-app SDK settings from the SoftLink portal. nil if the request fails.
    func fetchConfig(completion: @escaping ([String: Any]?) -> Void) {
        guard let url = URL(string: "\(baseUrl)/api/sdk/config") else { completion(nil); return }
        var request = URLRequest(url: url, timeoutInterval: 5)
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        session.dataTask(with: request) { data, response, _ in
            guard let data, let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { completion(nil); return }
            completion(json)
        }.resume()
    }

    func trackConversion(token: String, eventName: String, metadata: SoftLinkConversionMetadata?, completion: @escaping (Bool) -> Void) {
        guard let url = URL(string: "\(baseUrl)/api/links/\(token)/conversion") else { completion(false); return }
        var body: [String: Any] = ["event_name": eventName]
        if let metadata { body["metadata"] = metadata.toMap() }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        session.dataTask(with: request) { _, response, _ in
            completion((response as? HTTPURLResponse).map { (200...201).contains($0.statusCode) } ?? false)
        }.resume()
    }

    func triggerEvent(eventKey: String, triggerType: String, linkToken: String?, sequence: Int?, lastEventKey: String?, metadata: [String: Any]?, mode: SoftLinkEventsMode?, completion: @escaping (Bool) -> Void) {
        guard let url = URL(string: "\(baseUrl)/api/events/trigger") else { completion(false); return }
        var body: [String: Any] = ["event_key": eventKey, "trigger_type": triggerType, "platform": "ios"]
        if let linkToken { body["link_token"] = linkToken }
        if let sequence { body["sequence"] = sequence }
        if let lastEventKey { body["last_event_key"] = lastEventKey }
        if let metadata { body["metadata"] = metadata }
        if let mode { body["mode"] = mode == .test ? "test" : "live" }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        session.dataTask(with: request) { _, response, _ in
            completion((response as? HTTPURLResponse).map { (200...201).contains($0.statusCode) } ?? false)
        }.resume()
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    // Keys the SDK hashes (SHA-256, trimmed + lowercased) before sending.
    // Matching ignores case and underscores: first_name, firstName and FIRSTNAME all work.
    private static let hashedUserDataKeys: [String: String] = [
        "firstname": "firstName", "lastname": "lastName", "city": "city",
        "state": "state", "zip": "zip", "country": "country", "gender": "gender", "dob": "dob",
    ]

    private static func buildUserData(_ input: [String: Any]?) -> [String: Any] {
        var out: [String: Any] = [:]
        guard let input else { return out }
        for (key, value) in input {
            let normalizedKey = key.lowercased().replacingOccurrences(of: "_", with: "")
            if let canonical = hashedUserDataKeys[normalizedKey] {
                let text = "\(value)".trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !text.isEmpty { out[canonical] = sha256(text) }
            } else {
                if let str = value as? String, str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { continue }
                out[key] = value
            }
        }
        return out
    }

    /// Returns `id`, or nil when it is empty or all zeros (ad ID unavailable or opted out).
    static func cleanMaid(_ id: String?) -> String? {
        guard let id else { return nil }
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if trimmed.allSatisfy({ $0 == "0" || $0 == "-" }) { return nil }
        return trimmed
    }
}