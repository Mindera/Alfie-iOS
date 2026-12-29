// @generated
// This file was automatically generated and should not be edited.

import ApolloTestSupport
import BFFGraph

class CustomerLoginStart: MockObject {
  static let objectType: ApolloAPI.Object = BFFGraphAPI.Objects.CustomerLoginStart
  static let _mockFields = MockFields()
  typealias MockValueCollectionType = Array<Mock<CustomerLoginStart>>

  struct MockFields {
    @Field<String>("url") public var url
  }
}

extension Mock where O == CustomerLoginStart {
  convenience init(
    url: String? = nil
  ) {
    self.init()
    _setScalar(url, for: \.url)
  }
}
