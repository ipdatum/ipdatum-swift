import Foundation

public struct IpLocation: Codable, Sendable, Equatable {
    public let city: String?
    public let region: String?
    public let country: String?
    public let area: String?
    public let latitude: Double?
    public let longitude: Double?
    public let confidenceLevel: String?
    public let accuracyRadiusKm: Int?

    enum CodingKeys: String, CodingKey {
        case city, region, country, area, latitude, longitude
        case confidenceLevel = "confidence_level"
        case accuracyRadiusKm = "accuracy_radius_km"
    }
}

public struct IpNetwork: Codable, Sendable, Equatable {
    public let asn: Int?
    public let org: String?
    public let orgType: String?
    public let networkType: String?

    enum CodingKeys: String, CodingKey {
        case asn, org
        case orgType = "org_type"
        case networkType = "network_type"
    }
}

public struct IpSecurity: Codable, Sendable, Equatable {
    public let isCloud: Bool
    public let isDatacenter: Bool
    public let isVPN: Bool
    public let isProxy: Bool
    public let isTor: Bool
    public let isRelay: Bool
    public let isAbuser: Bool
    public let isMobile: Bool
    public let isSatellite: Bool
    public let isAnycast: Bool
    public let isIXP: Bool
    public let isBogon: Bool

    enum CodingKeys: String, CodingKey {
        case isCloud = "is_cloud"
        case isDatacenter = "is_datacenter"
        case isVPN = "is_vpn"
        case isProxy = "is_proxy"
        case isTor = "is_tor"
        case isRelay = "is_relay"
        case isAbuser = "is_abuser"
        case isMobile = "is_mobile"
        case isSatellite = "is_satellite"
        case isAnycast = "is_anycast"
        case isIXP = "is_ixp"
        case isBogon = "is_bogon"
    }
}

public struct IpLookupResponse: Codable, Sendable, Equatable {
    public let ip: String
    public let ipVersion: Int
    public let bogon: Bool
    public let location: IpLocation
    public let network: IpNetwork
    public let security: IpSecurity

    enum CodingKeys: String, CodingKey {
        case ip, bogon, location, network, security
        case ipVersion = "ip_version"
    }
}

public struct BatchResultItem: Codable, Sendable, Equatable {
    public let ip: String
    public let ipVersion: Int?
    public let bogon: Bool?
    public let location: IpLocation?
    public let network: IpNetwork?
    public let security: IpSecurity?
    public let error: String?
    public let message: String?

    public var isError: Bool {
        error != nil
    }

    enum CodingKeys: String, CodingKey {
        case ip, bogon, location, network, security, error, message
        case ipVersion = "ip_version"
    }
}

public struct BatchLookupResponse: Codable, Sendable, Equatable {
    public let count: Int
    public let results: [BatchResultItem]
}

public struct AsnLookupResponse: Codable, Sendable, Equatable {
    public let asn: Int
    public let asLabel: String
    public let org: String?
    public let orgType: String?
    public let country: String?
    public let rdap: JSONValue?

    enum CodingKeys: String, CodingKey {
        case asn, org, country, rdap
        case asLabel = "as_label"
        case orgType = "org_type"
    }
}

public struct DnsLookupResponse: Codable, Sendable, Equatable {
    public let query: String
    public let mode: String
    public let ptrName: String?
    public let ptrRecords: [String]?
    public let ipIntel: IpLookupResponse?
    public let aRecords: [String]?
    public let aaaaRecords: [String]?
    public let resolvedIPs: [IpLookupResponse]?

    enum CodingKeys: String, CodingKey {
        case query, mode
        case ptrName = "ptr_name"
        case ptrRecords = "ptr_records"
        case ipIntel = "ip_intel"
        case aRecords = "a_records"
        case aaaaRecords = "aaaa_records"
        case resolvedIPs = "resolved_ips"
    }
}

public struct WhoisLookupResponse: Codable, Sendable, Equatable {
    public let query: String
    public let queryType: String
    public let rdap: JSONValue?
    public let ipIntel: IpLookupResponse?

    enum CodingKeys: String, CodingKey {
        case query, rdap
        case queryType = "query_type"
        case ipIntel = "ip_intel"
    }
}

public struct HealthResponse: Codable, Sendable, Equatable {
    public let status: String
    public let service: String
    public let dbVersion: String

    enum CodingKeys: String, CodingKey {
        case status, service
        case dbVersion = "db_version"
    }
}

public struct RateLimitInfo: Sendable, Equatable {
    public let limit: Int?
    public let remaining: Int?
    public let lookupMs: Int?
    public let retryAfterSeconds: Int?
}
