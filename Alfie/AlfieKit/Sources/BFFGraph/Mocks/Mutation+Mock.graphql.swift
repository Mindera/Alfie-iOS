// @generated
// This file was automatically generated and should not be edited.

import ApolloTestSupport
import BFFGraph

class Mutation: MockObject {
  static let objectType: ApolloAPI.Object = BFFGraphAPI.Objects.Mutation
  static let _mockFields = MockFields()
  typealias MockValueCollectionType = Array<Mock<Mutation>>

  struct MockFields {
    @Field<Cart>("addToCart") public var addToCart
    @Field<Cart>("createCart") public var createCart
    @Field<CustomerSessionToken>("customerLoginComplete") public var customerLoginComplete
    @Field<CustomerLoginStart>("customerLoginStart") public var customerLoginStart
    @Field<CustomerSessionToken>("customerLoginWithPassword") public var customerLoginWithPassword
    @Field<Bool>("customerLogout") public var customerLogout
    @Field<Cart>("removeFromCart") public var removeFromCart
    @Field<Cart>("updateCart") public var updateCart
  }
}

extension Mock where O == Mutation {
  convenience init(
    addToCart: Mock<Cart>? = nil,
    createCart: Mock<Cart>? = nil,
    customerLoginComplete: Mock<CustomerSessionToken>? = nil,
    customerLoginStart: Mock<CustomerLoginStart>? = nil,
    customerLoginWithPassword: Mock<CustomerSessionToken>? = nil,
    customerLogout: Bool? = nil,
    removeFromCart: Mock<Cart>? = nil,
    updateCart: Mock<Cart>? = nil
  ) {
    self.init()
    _setEntity(addToCart, for: \.addToCart)
    _setEntity(createCart, for: \.createCart)
    _setEntity(customerLoginComplete, for: \.customerLoginComplete)
    _setEntity(customerLoginStart, for: \.customerLoginStart)
    _setEntity(customerLoginWithPassword, for: \.customerLoginWithPassword)
    _setScalar(customerLogout, for: \.customerLogout)
    _setEntity(removeFromCart, for: \.removeFromCart)
    _setEntity(updateCart, for: \.updateCart)
  }
}
