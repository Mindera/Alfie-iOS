import Model
import TestSeed
import XCTest

extension IntegrationTestCase {
    /// The `inStockVariants` anchor's variants, with the platform ids every cart write needs.
    /// Read raw because the domain `Product.Variant` does not yet carry a platform id.
    func twoAddableVariants() async throws -> (CartLineInput, CartLineInput) {
        let body = try await rawGraphQL(
            query: """
            query($handle: String!) {
                productDetails(handle: $handle) {
                    variants { id productId }
                }
            }
            """,
            variables: ["handle": SeedAnchors.InStockVariants.productSlug]
        )

        let data = try XCTUnwrap(body["data"] as? [String: Any])
        let product = try XCTUnwrap(data["productDetails"] as? [String: Any])
        let variants = try XCTUnwrap(product["variants"] as? [[String: Any]])

        let anchored: [CartLineInput] = try SeedAnchors.InStockVariants.variantIds.map { variantId in
            let variant = variants.first { $0["id"] as? String == variantId }
            let productId = try XCTUnwrap(
                variant?["productId"] as? String,
                "'\(SeedAnchors.InStockVariants.productSlug)' has no variant '\(variantId)'"
            )
            return CartLineInput(productId: productId, variantId: variantId, quantity: 1)
        }

        let shortfall = "The inStockVariants anchor names fewer than two variants"
        return (try XCTUnwrap(anchored.first, shortfall), try XCTUnwrap(anchored.dropFirst().first, shortfall))
    }

    /// Posts a query straight at the endpoint and returns the decoded JSON body. Used for seed
    /// discovery and for the raw error-shape assertion, both of which sit below the typed client.
    func rawGraphQL(query: String, variables: [String: String]) async throws -> [String: Any] {
        var request = graphQLRequest(timeout: 15)
        request.httpBody = try JSONSerialization.data(
            withJSONObject: ["query": query, "variables": variables]
        )

        let (data, _) = try await URLSession.shared.data(for: request)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
}
