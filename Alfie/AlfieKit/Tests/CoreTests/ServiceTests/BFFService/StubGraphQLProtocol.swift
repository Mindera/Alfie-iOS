import Foundation

final class StubGraphQLProtocol: URLProtocol {
    enum Response {
        case graphQL(String, status: Int = 200)
        case failure(Error)

        static func graphQLFailure(code: String, status: Int) -> Response {
            .graphQL(
                #"{"data":null,"errors":[{"message":"failed","extensions":{"code":"\#(code)","status":\#(status)}}]}"#,
                status: status == 401 ? 401 : 200
            )
        }
    }

    struct SentRequest {
        let operationName: String?
        let authorization: String?
        let body: String
    }

    private static let lock = NSLock()
    private static var storedResponse: Response?
    private static var storedResponsesByOperation: [String: Response] = [:]
    private static var storedSentRequests: [SentRequest] = []

    static var response: Response? {
        get { lock.withLock { storedResponse } }
        set { lock.withLock { storedResponse = newValue } }
    }

    static var requestCount: Int {
        lock.withLock { storedSentRequests.count }
    }

    static var sentRequests: [SentRequest] {
        lock.withLock { storedSentRequests }
    }

    static func respond(to operationName: String, with response: Response) {
        lock.withLock { storedResponsesByOperation[operationName] = response }
    }

    static func reset() {
        lock.withLock {
            storedResponse = nil
            storedResponsesByOperation = [:]
            storedSentRequests = []
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client else { return }
        let operationName = request.value(forHTTPHeaderField: "X-APOLLO-OPERATION-NAME")
        let sentRequest = SentRequest(
            operationName: operationName,
            authorization: request.value(forHTTPHeaderField: "Authorization"),
            body: Self.body(of: request)
        )
        let response = Self.lock.withLock {
            Self.storedSentRequests.append(sentRequest)
            return operationName.flatMap { Self.storedResponsesByOperation[$0] } ?? Self.storedResponse
        }
        switch response {
        case .graphQL(let body, let status):
            let httpResponse = HTTPURLResponse(
                url: request.url ?? URL(fileURLWithPath: "/"),
                statusCode: status,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )
            if let httpResponse {
                client.urlProtocol(self, didReceive: httpResponse, cacheStoragePolicy: .notAllowed)
            }
            client.urlProtocol(self, didLoad: Data(body.utf8))
            client.urlProtocolDidFinishLoading(self)

        case .failure(let error):
            client.urlProtocol(self, didFailWithError: error)

        case nil:
            client.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
        }
    }

    override func stopLoading() { }

    private static func body(of request: URLRequest) -> String {
        if let data = request.httpBody {
            return String(decoding: data, as: UTF8.self)
        }
        guard let stream = request.httpBodyStream else { return "" }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: buffer.count)
            guard read > 0 else { break }
            data.append(buffer, count: read)
        }
        return String(decoding: data, as: UTF8.self)
    }
}
