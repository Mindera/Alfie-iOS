// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI

public extension BFFGraphAPI {
  class MeQuery: GraphQLQuery {
    public static let operationName: String = "MeQuery"
    public static let operationDocument: ApolloAPI.OperationDocument = .init(
      definition: .init(
        #"query MeQuery { me { __typename ...CustomerFragment } }"#,
        fragments: [CustomerFragment.self]
      ))

    public init() {}

    public struct Data: BFFGraphAPI.SelectionSet {
      public let __data: DataDict
      public init(_dataDict: DataDict) { __data = _dataDict }

      public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.Query }
      public static var __selections: [ApolloAPI.Selection] { [
        .field("me", Me.self),
      ] }

      /// The logged-in customer. Needs a customer session token.
      public var me: Me { __data["me"] }

      /// Me
      ///
      /// Parent Type: `OmniCustomer`
      public struct Me: BFFGraphAPI.SelectionSet {
        public let __data: DataDict
        public init(_dataDict: DataDict) { __data = _dataDict }

        public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.OmniCustomer }
        public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .fragment(CustomerFragment.self),
        ] }

        public var email: String { __data["email"] }
        public var firstName: String? { __data["firstName"] }

        public struct Fragments: FragmentContainer {
          public let __data: DataDict
          public init(_dataDict: DataDict) { __data = _dataDict }

          public var customerFragment: CustomerFragment { _toFragment() }
        }
      }
    }
  }

}