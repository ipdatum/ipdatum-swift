import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import IPDatum

final class MockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var fixturesDir: URL!

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        let pathAndQuery = url.query.map { "\(url.path)?\($0)" } ?? url.path

        func respond(status: Int, data: Data, headers: [String: String] = ["Content-Type": "application/json"]) {
            let resp = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
            client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        }

        func fixture(_ name: String) -> Data {
            try! Data(contentsOf: Self.fixturesDir.appendingPathComponent(name))
        }

        switch pathAndQuery {
        case "/v1/ip", "/v1/ip/88.198.47.21":
            respond(status: 200, data: fixture("ip_city.json"))
        case "/v1/ip/192.168.1.1":
            respond(status: 200, data: fixture("ip_bogon.json"))
        case "/v1/ip/2606:4700:4700::1111", "/v1/ip/2606%3A4700%3A4700%3A%3A1111":
            respond(status: 200, data: fixture("ip_v6.json"))
        case "/v1/ip/batch":
            respond(status: 200, data: fixture("batch_mixed.json"))
        case "/v1/asn/AS15169":
            respond(status: 200, data: fixture("asn_15169.json"))
        case "/v1/dns?q=8.8.8.8":
            respond(status: 200, data: fixture("dns_reverse.json"))
        case "/v1/dns?q=ipdatum.com":
            respond(status: 200, data: fixture("dns_forward.json"))
        case "/v1/whois/8.8.8.8":
            respond(status: 200, data: fixture("whois_ip.json"))
        case "/v1/health":
            respond(status: 200, data: fixture("health.json"))
        case "/v1/ip/4.2.9.0":
            respond(
                status: 429,
                data: Data(#"{"error":"rate_limited","message":"Slow down"}"#.utf8),
                headers: ["Content-Type": "application/json", "Retry-After": "120"]
            )
        case "/v1/ip/5.0.2.0":
            respond(status: 502, data: Data("<html>502 Bad Gateway</html>".utf8), headers: ["Content-Type": "text/html"])
        default:
            respond(status: 404, data: Data(#"{"error":"not_found"}"#.utf8))
        }
    }

    override func stopLoading() {}
}

final class IPDatumTests: XCTestCase {
    private var client: IPDatumClient!

    override func setUp() {
        super.setUp()
        let testFile = URL(fileURLWithPath: #filePath)
        MockURLProtocol.fixturesDir = testFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("fixtures")

        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [MockURLProtocol.self]
        client = IPDatumClient(
            apiKey: "ipd_swift_key",
            baseURL: URL(string: "https://mock.ipdatum.local")!,
            session: URLSession(configuration: cfg)
        )
    }

    func testAllEndpointsAndEdgeCases() async throws {
        let city = try await client.lookup("")
        XCTAssertEqual(city.location.city, "Falkenstein")
        XCTAssertEqual(city.network.asn, 24940)

        let bogon = try await client.lookup("192.168.1.1")
        XCTAssertTrue(bogon.bogon)
        XCTAssertNil(bogon.location.city)
        XCTAssertNil(bogon.network.asn)

        let v6 = try await client.lookup("2606:4700:4700::1111")
        XCTAssertEqual(v6.ipVersion, 6)
        XCTAssertTrue(v6.security.isAnycast)

        let batch = try await client.batch(["8.8.8.8", "1.1.1.0/24"])
        XCTAssertEqual(batch.count, 2)
        XCTAssertFalse(batch.results[0].isError)
        XCTAssertTrue(batch.results[1].isError)

        let asn = try await client.asn("AS15169")
        XCTAssertEqual(asn.asn, 15169)
        XCTAssertNotNil(asn.rdap)

        let dnsRev = try await client.dns("8.8.8.8")
        XCTAssertEqual(dnsRev.mode, "reverse_ptr")

        let dnsFwd = try await client.dns("ipdatum.com")
        XCTAssertEqual(dnsFwd.mode, "forward_host")

        let whois = try await client.whois("8.8.8.8")
        XCTAssertEqual(whois.queryType, "ip")

        let h = try await client.health()
        XCTAssertEqual(h.status, "ok")

        do {
            _ = try await client.lookup("../health")
            XCTFail("Expected traversal error")
        } catch let err as IPDatumError {
            XCTAssertEqual(err.code, "invalid_input")
        }

        do {
            _ = try await client.lookup("4.2.9.0")
            XCTFail("Expected 429 error")
        } catch let err as IPDatumError {
            XCTAssertTrue(err.isRateLimited)
            XCTAssertEqual(err.retryAfterSeconds, 120)
        }

        do {
            _ = try await client.lookup("5.0.2.0")
            XCTFail("Expected 502 error")
        } catch let err as IPDatumError {
            XCTAssertEqual(err.status, 502)
            XCTAssertTrue(err.body.contains("Bad Gateway"))
        }
    }
}
