// @generated
// This file was automatically generated and should not be edited.

import ApolloAPI

public protocol BFFGraphAPI_SelectionSet: ApolloAPI.SelectionSet & ApolloAPI.RootSelectionSet
where Schema == BFFGraphAPI.SchemaMetadata {}

public protocol BFFGraphAPI_InlineFragment: ApolloAPI.SelectionSet & ApolloAPI.InlineFragment
where Schema == BFFGraphAPI.SchemaMetadata {}

public protocol BFFGraphAPI_MutableSelectionSet: ApolloAPI.MutableRootSelectionSet
where Schema == BFFGraphAPI.SchemaMetadata {}

public protocol BFFGraphAPI_MutableInlineFragment: ApolloAPI.MutableSelectionSet & ApolloAPI.InlineFragment
where Schema == BFFGraphAPI.SchemaMetadata {}

public extension BFFGraphAPI {
  typealias SelectionSet = BFFGraphAPI_SelectionSet

  typealias InlineFragment = BFFGraphAPI_InlineFragment

  typealias MutableSelectionSet = BFFGraphAPI_MutableSelectionSet

  typealias MutableInlineFragment = BFFGraphAPI_MutableInlineFragment

  enum SchemaMetadata: ApolloAPI.SchemaMetadata {
    public static let configuration: any ApolloAPI.SchemaConfiguration.Type = SchemaConfiguration.self

    public static func objectType(forTypename typename: String) -> ApolloAPI.Object? {
      switch typename {
      case "BarcodeMatch": return BFFGraphAPI.Objects.BarcodeMatch
      case "Cart": return BFFGraphAPI.Objects.Cart
      case "CartItem": return BFFGraphAPI.Objects.CartItem
      case "CartTotals": return BFFGraphAPI.Objects.CartTotals
      case "CategoryPriceRange": return BFFGraphAPI.Objects.CategoryPriceRange
      case "CustomerLoginStart": return BFFGraphAPI.Objects.CustomerLoginStart
      case "CustomerSessionToken": return BFFGraphAPI.Objects.CustomerSessionToken
      case "Image": return BFFGraphAPI.Objects.Image
      case "Inventory": return BFFGraphAPI.Objects.Inventory
      case "Menu": return BFFGraphAPI.Objects.Menu
      case "MenuItem": return BFFGraphAPI.Objects.MenuItem
      case "Money": return BFFGraphAPI.Objects.Money
      case "MoneyRange": return BFFGraphAPI.Objects.MoneyRange
      case "Mutation": return BFFGraphAPI.Objects.Mutation
      case "OmniCustomer": return BFFGraphAPI.Objects.OmniCustomer
      case "OmniProduct": return BFFGraphAPI.Objects.OmniProduct
      case "PageInfo": return BFFGraphAPI.Objects.PageInfo
      case "ProductListResponse": return BFFGraphAPI.Objects.ProductListResponse
      case "ProductVariant": return BFFGraphAPI.Objects.ProductVariant
      case "Query": return BFFGraphAPI.Objects.Query
      case "Suggestion": return BFFGraphAPI.Objects.Suggestion
      case "SuggestionBrand": return BFFGraphAPI.Objects.SuggestionBrand
      case "SuggestionKeyword": return BFFGraphAPI.Objects.SuggestionKeyword
      case "SuggestionProduct": return BFFGraphAPI.Objects.SuggestionProduct
      case "VariantOption": return BFFGraphAPI.Objects.VariantOption
      default: return nil
      }
    }
  }

  enum Objects {}
  enum Interfaces {}
  enum Unions {}

}