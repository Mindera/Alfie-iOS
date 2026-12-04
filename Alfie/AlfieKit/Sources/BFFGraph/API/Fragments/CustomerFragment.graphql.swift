// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI

public extension BFFGraphAPI {
  struct CustomerFragment: BFFGraphAPI.SelectionSet, Fragment {
    public static var fragmentDefinition: StaticString {
      #"fragment CustomerFragment on OmniCustomer { __typename email firstName }"#
    }

    public let __data: DataDict
    public init(_dataDict: DataDict) { __data = _dataDict }

    public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.OmniCustomer }
    public static var __selections: [ApolloAPI.Selection] { [
      .field("__typename", String.self),
      .field("email", String.self),
      .field("firstName", String?.self),
    ] }

    public var email: String { __data["email"] }
    public var firstName: String? { __data["firstName"] }
  }

}