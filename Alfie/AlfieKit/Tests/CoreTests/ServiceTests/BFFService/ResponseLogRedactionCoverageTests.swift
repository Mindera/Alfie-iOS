@testable import Core
import Foundation
import XCTest

/// Reads the generated GraphQL sources, so an operation that starts returning Customer data fails
/// here until `ResponseLogInterceptor` redacts it.
final class ResponseLogRedactionCoverageTests: XCTestCase {
    func test_every_operation_returning_customer_data_has_its_response_redacted() throws {
        let api = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../../../Sources/BFFGraph/API")
            .standardizedFileURL
        let fragments = try sources(in: api.appendingPathComponent("Fragments"))
        let operations = try sources(in: api.appendingPathComponent("Operations"))

        var customerFragments = Set(fragments.filter { selectsCustomerType($0.source) }.map(\.name))
        var grew = true
        while grew {
            let reaching = fragments.filter { fragment in
                customerFragments.contains { fragment.source.contains("\($0).self") }
            }
            grew = !Set(reaching.map(\.name)).isSubset(of: customerFragments)
            customerFragments.formUnion(reaching.map(\.name))
        }

        let customerOperations = operations.filter { operation in
            selectsCustomerType(operation.source)
                || customerFragments.contains { operation.source.contains("\($0).self") }
        }

        XCTAssertFalse(customerOperations.isEmpty)
        for operation in customerOperations {
            XCTAssertTrue(
                ResponseLogInterceptor.customerDataOperations.contains(operation.name),
                "\(operation.name) returns Customer data: add it to ResponseLogInterceptor.customerDataOperations"
            )
        }
    }

    private func selectsCustomerType(_ source: String) -> Bool {
        source.range(of: #"Objects\.\w*Customer\w*"#, options: .regularExpression) != nil
    }

    private func sources(in directory: URL) throws -> [(name: String, source: String)] {
        let files = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.lastPathComponent.hasSuffix(".graphql.swift") } ?? []
        return try files.map { file in
            (
                name: file.lastPathComponent.replacingOccurrences(of: ".graphql.swift", with: ""),
                source: try String(contentsOf: file, encoding: .utf8)
            )
        }
    }
}
