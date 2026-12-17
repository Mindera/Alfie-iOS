// @generated
// This file was automatically generated and should not be edited.

import ApolloTestSupport
import BFFGraph

class CustomerSessionToken: MockObject {
  static let objectType: ApolloAPI.Object = BFFGraphAPI.Objects.CustomerSessionToken
  static let _mockFields = MockFields()
  typealias MockValueCollectionType = Array<Mock<CustomerSessionToken>>

  struct MockFields {
    @Field<String>("expiresAt") public var expiresAt
    @Field<String>("token") public var token
  }
}

extension Mock where O == CustomerSessionToken {
  convenience init(
    expiresAt: String? = nil,
    token: String? = nil
  ) {
    self.init()
    _setScalar(expiresAt, for: \.expiresAt)
    _setScalar(token, for: \.token)
  }
}
