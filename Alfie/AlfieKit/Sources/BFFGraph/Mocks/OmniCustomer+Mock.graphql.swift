// @generated
// This file was automatically generated and should not be edited.

import ApolloTestSupport
import BFFGraph

class OmniCustomer: MockObject {
  static let objectType: ApolloAPI.Object = BFFGraphAPI.Objects.OmniCustomer
  static let _mockFields = MockFields()
  typealias MockValueCollectionType = Array<Mock<OmniCustomer>>

  struct MockFields {
    @Field<String>("email") public var email
    @Field<String>("firstName") public var firstName
  }
}

extension Mock where O == OmniCustomer {
  convenience init(
    email: String? = nil,
    firstName: String? = nil
  ) {
    self.init()
    _setScalar(email, for: \.email)
    _setScalar(firstName, for: \.firstName)
  }
}
