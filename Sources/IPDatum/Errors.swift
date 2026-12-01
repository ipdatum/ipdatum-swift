import Foundation

/// Error thrown by `IPDatumClient` on validation failures, transport errors, or non-2xx API responses.
public struct IPDatumError: Error, Sendable, Equatable {
    public let status: Int
    public let code: String
    public let message: String
    public let retryAfterSeconds: Int?
    public let body: String

    public init(
        message: String,
        status: Int = 0,
        code: String = "api_error",
        retryAfterSeconds: Int? = nil,
        body: String = ""
    ) {
        self.message = message
        self.status = status
        self.code = code
        self.retryAfterSeconds = retryAfterSeconds
        self.body = body
    }

    /// True if the API rejected the request with HTTP 429 Too Many Requests.
    public var isRateLimited: Bool {
        status == 429
    }
}
