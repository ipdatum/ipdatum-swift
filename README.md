# IPDatum for Swift

Official zero-dependency Swift Package for [IPDatum](https://www.ipdatum.com) — dual-stack IPv4 & IPv6 geolocation, ASN metadata, VPN/proxy/Tor/cloud detection, reverse & forward DNS, and RDAP/WHOIS intelligence.

Works immediately on the **free keyless tier (1,000 requests/day)** or with an API key from the [IPDatum Dashboard](https://www.ipdatum.com/dashboard).

## Installation (Swift Package Manager)

Add `https://github.com/ipdatum/ipdatum-swift.git` to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/ipdatum/ipdatum-swift.git", from: "1.0.0"),
]
```

## Quick Start

```swift
import IPDatum

let client = IPDatumClient() // or IPDatumClient(apiKey: "ipd_...")

let info = try await client.lookup("88.198.47.21")
print(info.location.city ?? "", info.location.country ?? "", info.security.isVPN)

// Batch up to 100 IPs (browser tool: https://www.ipdatum.com/bulk-ip-lookup)
let batch = try await client.batch(["8.8.8.8", "2606:4700:4700::1111"])
let asn = try await client.asn("AS15169")
let dns = try await client.dns("8.8.8.8")
let whois = try await client.whois("8.8.8.8")
```

## Documentation & Links

- **API Reference:** [https://www.ipdatum.com/docs](https://www.ipdatum.com/docs)
- **Remote MCP Server:** [https://www.ipdatum.com/docs/mcp](https://www.ipdatum.com/docs/mcp)
- **API Keys & Usage:** [https://www.ipdatum.com/dashboard](https://www.ipdatum.com/dashboard)

## License

MIT — see [LICENSE](https://github.com/ipdatum/ipdatum-swift/blob/main/LICENSE).
