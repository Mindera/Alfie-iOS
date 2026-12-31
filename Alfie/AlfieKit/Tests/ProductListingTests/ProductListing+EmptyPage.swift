import Mocks
import Model

extension ProductListing {
    static func emptyWithNextPage(
        title: String = "",
        totalCount: Int? = 0,
        endCursor: String? = "cursor-1"
    ) -> ProductListing {
        .fixture(
            title: title,
            pagination: .fixture(totalCount: totalCount, endCursor: endCursor, hasNextPage: true),
            products: []
        )
    }
}
