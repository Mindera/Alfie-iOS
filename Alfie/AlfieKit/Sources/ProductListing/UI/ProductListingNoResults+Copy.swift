import Model
import SharedUI

extension ProductListingNoResults {
    var title: String {
        switch self {
        case .searchTerm(let searchTerm):
            return L10n.Search.Screen.NoResultsView.term(searchTerm)

        case .listing:
            return L10n.Plp.NoResults.title
        }
    }

    var message: String {
        switch self {
        case .searchTerm:
            return L10n.Search.Screen.NoResultsView.message

        case .listing:
            return L10n.Plp.NoResults.message
        }
    }
}
