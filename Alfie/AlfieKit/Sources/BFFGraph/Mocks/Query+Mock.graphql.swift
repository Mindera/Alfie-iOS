// @generated
// This file was automatically generated and should not be edited.

import ApolloTestSupport
import BFFGraph

class Query: MockObject {
  static let objectType: ApolloAPI.Object = BFFGraphAPI.Objects.Query
  static let _mockFields = MockFields()
  typealias MockValueCollectionType = Array<Mock<Query>>

  struct MockFields {
    @Field<Cart>("cart") public var cart
    @Field<CategoryPriceRange>("categoryPriceRange") public var categoryPriceRange
    @Field<GraphQLEnum<BFFGraphAPI.CustomerLoginMethod>>("customerLoginMethod") public var customerLoginMethod
    @Field<OmniCustomer>("me") public var me
    @Field<Menu>("menu") public var menu
    @Field<BarcodeMatch>("productByBarcode") public var productByBarcode
    @Field<OmniProduct>("productDetails") public var productDetails
    @Field<ProductListResponse>("productList") public var productList
    @Field<[OmniProduct]>("relatedProducts") public var relatedProducts
    @Field<ProductListResponse>("searchProducts") public var searchProducts
    @Field<Suggestion>("suggestion") public var suggestion
  }
}

extension Mock where O == Query {
  convenience init(
    cart: Mock<Cart>? = nil,
    categoryPriceRange: Mock<CategoryPriceRange>? = nil,
    customerLoginMethod: GraphQLEnum<BFFGraphAPI.CustomerLoginMethod>? = nil,
    me: Mock<OmniCustomer>? = nil,
    menu: Mock<Menu>? = nil,
    productByBarcode: Mock<BarcodeMatch>? = nil,
    productDetails: Mock<OmniProduct>? = nil,
    productList: Mock<ProductListResponse>? = nil,
    relatedProducts: [Mock<OmniProduct>]? = nil,
    searchProducts: Mock<ProductListResponse>? = nil,
    suggestion: Mock<Suggestion>? = nil
  ) {
    self.init()
    _setEntity(cart, for: \.cart)
    _setEntity(categoryPriceRange, for: \.categoryPriceRange)
    _setScalar(customerLoginMethod, for: \.customerLoginMethod)
    _setEntity(me, for: \.me)
    _setEntity(menu, for: \.menu)
    _setEntity(productByBarcode, for: \.productByBarcode)
    _setEntity(productDetails, for: \.productDetails)
    _setEntity(productList, for: \.productList)
    _setList(relatedProducts, for: \.relatedProducts)
    _setEntity(searchProducts, for: \.searchProducts)
    _setEntity(suggestion, for: \.suggestion)
  }
}
