// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI

public extension BFFGraphAPI {
  struct CustomerSessionTokenFragment: BFFGraphAPI.SelectionSet, Fragment {
    public static var fragmentDefinition: StaticString {
      #"fragment CustomerSessionTokenFragment on CustomerSessionToken { __typename token expiresAt }"#
    }

    public let __data: DataDict
    public init(_dataDict: DataDict) { __data = _dataDict }

    public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.CustomerSessionToken }
    public static var __selections: [ApolloAPI.Selection] { [
      .field("__typename", String.self),
      .field("token", String.self),
      .field("expiresAt", String.self),
    ] }

    public var token: String { __data["token"] }
    /// When the session, and so the token, ends. ISO 8601 UTC.
    public var expiresAt: String { __data["expiresAt"] }
  }

}