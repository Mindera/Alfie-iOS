// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI

public extension BFFGraphAPI {
  class CustomerLoginStartMutation: GraphQLMutation {
    public static let operationName: String = "CustomerLoginStartMutation"
    public static let operationDocument: ApolloAPI.OperationDocument = .init(
      definition: .init(
        #"mutation CustomerLoginStartMutation { customerLoginStart { __typename ...CustomerLoginStartFragment } }"#,
        fragments: [CustomerLoginStartFragment.self]
      ))

    public init() {}

    public struct Data: BFFGraphAPI.SelectionSet {
      public let __data: DataDict
      public init(_dataDict: DataDict) { __data = _dataDict }

      public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.Mutation }
      public static var __selections: [ApolloAPI.Selection] { [
        .field("customerLoginStart", CustomerLoginStart.self),
      ] }

      /// Only for platforms whose customerLoginMethod is HOSTED.
      public var customerLoginStart: CustomerLoginStart { __data["customerLoginStart"] }

      /// CustomerLoginStart
      ///
      /// Parent Type: `CustomerLoginStart`
      public struct CustomerLoginStart: BFFGraphAPI.SelectionSet {
        public let __data: DataDict
        public init(_dataDict: DataDict) { __data = _dataDict }

        public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.CustomerLoginStart }
        public static var __selections: [ApolloAPI.Selection] { [
          .field("__typename", String.self),
          .fragment(CustomerLoginStartFragment.self),
        ] }

        public var url: String { __data["url"] }

        public struct Fragments: FragmentContainer {
          public let __data: DataDict
          public init(_dataDict: DataDict) { __data = _dataDict }

          public var customerLoginStartFragment: CustomerLoginStartFragment { _toFragment() }
        }
      }
    }
  }

}