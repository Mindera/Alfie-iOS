import XCTest

/// The Mock BFF's Injected fault on cart reads (Alfie-BFF `docs/mock-platform.md`): one switch for
/// the whole BFF, so whoever switches it on must switch it off, and no other cart test may run
/// against that BFF while it is on. Keep `AlfieUI.xctestplan` serial.
enum CartReadFault {
    struct SwitchFailed: Error, CustomStringConvertible {
        let method: String
        let url: URL
        let status: Int?

        var description: String {
            "\(method) \(url.absoluteString) answered \(status.map(String.init) ?? "nothing"), expected 204. "
                + "The route needs a Mock BFF from an up-to-date Alfie-BFF main."
        }
    }

    static func switchOn() throws {
        try send("PUT")
    }

    static func switchOff() throws {
        try send("DELETE")
    }

    /// `AlfieUI.xctestplan` forwards `ALFIE_BFF_BASE_URL`; an empty or un-expanded (`$(…)`) value
    /// means it was not set.
    private static var bffBaseURL: String {
        let value = ProcessInfo.processInfo.environment["ALFIE_BFF_BASE_URL"]
        if let value, !value.isEmpty, !value.hasPrefix("$(") {
            return value
        }
        return "http://localhost:3000"
    }

    private static func send(_ method: String) throws {
        let url = try XCTUnwrap(URL(string: bffBaseURL)).appendingPathComponent("mock/faults/cart-read")
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = method
        if let apiKey = AlfieUITestCase.bffApiKey {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let answered = DispatchSemaphore(value: 0)
        var status: Int?
        URLSession.shared.dataTask(with: request) { _, response, _ in
            status = (response as? HTTPURLResponse)?.statusCode
            answered.signal()
        }
        .resume()
        answered.wait()

        guard status == 204 else {
            throw SwitchFailed(method: method, url: url, status: status)
        }
    }
}
