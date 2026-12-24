// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI

public extension BFFGraphAPI {
  class CustomerLoginCompleteMutation: GraphQLMutation {
    public static let operationName: String = "CustomerLoginCompleteMutation"
    public static let operationDocument: ApolloAPI.OperationDocument = .init(
      definition: .init(
        #"mutation CustomerLoginCompleteMutation($code: String!, $state: String!) { customerLoginComplete(code: $code, state: $state) { __typename ...CustomerSessionTokenFragment } }"#,
        fragments: [CustomerSessionTokenFragment.self]
      ))

    public var code: String
    public var state: String

    public init(
      code: String,
      state: String
    ) {
      self.code = code
      self.state = state
    }

    public var __variables: Variables? { [
      "code": code,
      "state": state
    ] }

    public struct Data: BFFGraphAPI.SelectionSet {
      public let __data: DataDict
      public init(_dataDict: DataDict) { __data = _dataDict }

      public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.Mutation }
      public static var __selections: [ApolloAPI.Selection] { [
        .field("customerLoginComplete", CustomerLoginComplete.self, arguments: [
          "code": .variable("code"),
          "state": .variable("state")
        ]),
      ] }

      /// Finishes a hosted login with the `code` and `state` from the redirect.
      public var customerLoginComplete: CustomerLoginComplete { __data["customerLoginComplete"] }

      /// CustomerLoginComplete
      ///
      /// Parent Type: `CustomerSessionToken`
      public struct CustomerLoginComplete: BFFGraphAPI.SelectionSet {
        public let __data: DataDict
        public init(_dataDict: DataDict) { __data = _dataDict }

        public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.CustomerSessionToken }
        public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .fragment(CustomerSessionTokenFragment.self),
        ] }

        public var token: String { __data["token"] }
        /// When the session, and so the token, ends. ISO 8601 UTC.
        public var expiresAt: String { __data["expiresAt"] }

        public struct Fragments: FragmentContainer {
          public let __data: DataDict
          public init(_dataDict: DataDict) { __data = _dataDict }

          public var customerSessionTokenFragment: CustomerSessionTokenFragment { _toFragment() }
        }
      }
    }
  }

}