// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI

public extension BFFGraphAPI {
  class CustomerLoginWithPasswordMutation: GraphQLMutation {
    public static let operationName: String = "CustomerLoginWithPasswordMutation"
    public static let operationDocument: ApolloAPI.OperationDocument = .init(
      definition: .init(
        #"mutation CustomerLoginWithPasswordMutation($email: String!, $password: String!) { customerLoginWithPassword(email: $email, password: $password) { __typename ...CustomerSessionTokenFragment } }"#,
        fragments: [CustomerSessionTokenFragment.self]
      ))

    public var email: String
    public var password: String

    public init(
      email: String,
      password: String
    ) {
      self.email = email
      self.password = password
    }

    public var __variables: Variables? { [
      "email": email,
      "password": password
    ] }

    public struct Data: BFFGraphAPI.SelectionSet {
      public let __data: DataDict
      public init(_dataDict: DataDict) { __data = _dataDict }

      public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.Mutation }
      public static var __selections: [ApolloAPI.Selection] { [
        .field("customerLoginWithPassword", CustomerLoginWithPassword.self, arguments: [
          "email": .variable("email"),
          "password": .variable("password")
        ]),
      ] }

      /// Only for platforms whose customerLoginMethod is PASSWORD.
      public var customerLoginWithPassword: CustomerLoginWithPassword { __data["customerLoginWithPassword"] }

      /// CustomerLoginWithPassword
      ///
      /// Parent Type: `CustomerSessionToken`
      public struct CustomerLoginWithPassword: BFFGraphAPI.SelectionSet {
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