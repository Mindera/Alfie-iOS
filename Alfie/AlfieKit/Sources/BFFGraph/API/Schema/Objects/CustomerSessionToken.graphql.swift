// @generated
// This file was automatically generated and should not be edited.

import ApolloAPI

public extension BFFGraphAPI.Objects {
  /// Send `token` as `Authorization: Bearer <token>` while logged in. It works until `expiresAt`, when the session ends; then log in again.
  static let CustomerSessionToken = ApolloAPI.Object(
    typename: "CustomerSessionToken",
    implementedInterfaces: [],
    keyFields: nil
  )
}