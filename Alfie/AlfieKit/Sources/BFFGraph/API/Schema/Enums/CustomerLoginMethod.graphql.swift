// @generated
// This file was automatically generated and should not be edited.

import ApolloAPI

public extension BFFGraphAPI {
  /// How the channel logs a customer in: through the platform's hosted login page, or with an email and password sent to the BFF.
  enum CustomerLoginMethod: String, EnumType {
    case hosted = "HOSTED"
    case password = "PASSWORD"
  }

}