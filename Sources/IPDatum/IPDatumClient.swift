import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Official async/await client for IPDatum (https://www.ipdatum.com).
public final class IPDatumClient: Sendable {
    public static let defaultBaseURL = URL(string: "https://api.ipdatum.com")!
    public static let sdkVersion = "1.0.0"

    public let baseURL: URL
    public let apiKey: String?
    public let timeoutInterval: TimeInterval
    public let userAgent: String
    private let session: URLSession

    public init(
        apiKey: String? = nil,
        baseURL: URL = IPDatumClient.defaultBaseURL,
        timeoutInterval: TimeInterval = 10.0,
        userAgent: String = "ipdatum-swift/\(IPDatumClient.sdkVersion)",
        session: URLSession = .shared
    ) {
        let trimmedKey = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.apiKey = (trimmedKey?.isEmpty == false) ? trimmedKey : nil
        self.baseURL = baseURL
        self.timeoutInterval = timeoutInterval
        self.userAgent = userAgent
        self.session = session
    }

    /// Look up geolocation, ASN, and security flags for `ip` (or caller IP if omitted/empty).
    public func lookup(_ ip: String? = nil) async throws -> IpLookupResponse {
        let trimmed = (ip ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let path: String
        if trimmed.isEmpty {
            path = "/v1/ip"
        } else {
            let escaped = try validatePathValue(trimmed, label: "ip")
            path = "/v1/ip/\(escaped)"
        }
        return try await request(method: "GET", pathAndQuery: path, body: nil)
    }

    /// Look up 1 to 100 IPv4/IPv6 addresses in a single `POST /v1/ip/batch` call.
    public func batch(_ ips: [String]) async throws -> BatchLookupResponse {
        if ips.isEmpty || ips.count > 100 {
            throw IPDatumError(
                message: "batch(_:) requires between 1 and 100 IP addresses",
                status: 0,
                code: "invalid_batch_size"
            )
        }
        let body = try JSONEncoder().encode(["ips": ips])
        return try await request(method: "POST", pathAndQuery: "/v1/ip/batch", body: body)
    }

    /// Fetch ASN metadata and RDAP details (`"15169"` or `"AS15169"`).
    public func asn(_ asnValue: String) async throws -> AsnLookupResponse {
        let escaped = try validatePathValue(asnValue, label: "asn")
        return try await request(method: "GET", pathAndQuery: "/v1/asn/\(escaped)", body: nil)
    }

    /// Perform reverse PTR or forward DNS + IP intelligence resolution.
    public func dns(_ query: String) async throws -> DnsLookupResponse {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            throw IPDatumError(message: "dns(_:) requires a non-empty query", status: 0, code: "invalid_input")
        }
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?")
        let qEsc = trimmed.addingPercentEncoding(withAllowedCharacters: allowed) ?? trimmed
        return try await request(method: "GET", pathAndQuery: "/v1/dns?q=\(qEsc)", body: nil)
    }

    /// Fetch live RDAP / WHOIS ownership records for an IP, ASN, or domain.
    public func whois(_ query: String) async throws -> WhoisLookupResponse {
        let escaped = try validatePathValue(query, label: "whois query")
        return try await request(method: "GET", pathAndQuery: "/v1/whois/\(escaped)", body: nil)
    }

    /// Check API service health and active database version.
    public func health() async throws -> HealthResponse {
        return try await request(method: "GET", pathAndQuery: "/v1/health", body: nil)
    }

    private func validatePathValue(_ raw: String, label: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            throw IPDatumError(message: "\(label) must not be empty", status: 0, code: "invalid_input")
        }
        for bad in ["/", "\\", "..", "%", "?", "#"] {
            if trimmed.contains(bad) {
                throw IPDatumError(message: "\(label) contains invalid path characters", status: 0, code: "invalid_input")
            }
        }
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: ":/?#[]@")
        return trimmed.addingPercentEncoding(withAllowedCharacters: allowed) ?? trimmed
    }

    private func request<T: Decodable>(
        method: String,
        pathAndQuery: String,
        body: Data?
    ) async throws -> T {
        let baseStr = baseURL.absoluteString.hasSuffix("/")
            ? String(baseURL.absoluteString.dropLast())
            : baseURL.absoluteString
        guard let url = URL(string: "\(baseStr)\(pathAndQuery)") else {
            throw IPDatumError(message: "Invalid URL: \(pathAndQuery)", status: 0, code: "invalid_url")
        }

        var req = URLRequest(url: url, timeoutInterval: timeoutInterval)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if let key = apiKey {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        if let payload = body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = payload
        }

        let (data, response): (Data, URLResponse) = try await withCheckedThrowingContinuation { cont in
            let task = session.dataTask(with: req) { data, response, err in
                if let err = err {
                    cont.resume(throwing: IPDatumError(message: err.localizedDescription, status: 0, code: "network_error"))
                    return
                }
                guard let response = response else {
                    cont.resume(throwing: IPDatumError(message: "Empty HTTP response", status: 0, code: "network_error"))
                    return
                }
                cont.resume(returning: (data ?? Data(), response))
            }
            task.resume()
        }

        guard let httpResp = response as? HTTPURLResponse else {
            throw IPDatumError(message: "Expected HTTPURLResponse", status: 0, code: "network_error")
        }

        let retryAfter = parseRetryAfter(httpResp.value(forHTTPHeaderField: "Retry-After"))
        let bodyStr = String(data: data, encoding: .utf8) ?? ""

        if !(200..<300).contains(httpResp.statusCode) {
            var code = "http_\(httpResp.statusCode)"
            var message = "IPDatum API error (\(httpResp.statusCode))"
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if let c = obj["error"] as? String { code = c }
                if let m = obj["message"] as? String { message = m }
            }
            throw IPDatumError(
                message: message,
                status: httpResp.statusCode,
                code: code,
                retryAfterSeconds: retryAfter,
                body: bodyStr
            )
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw IPDatumError(
                message: "JSON decode failed: \(error)",
                status: httpResp.statusCode,
                code: "invalid_json",
                retryAfterSeconds: retryAfter,
                body: bodyStr
            )
        }
    }

    private func parseRetryAfter(_ raw: String?) -> Int? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return Int(trimmed)
    }
}
