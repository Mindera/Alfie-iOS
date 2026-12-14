// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI

public extension BFFGraphAPI {
  class CustomerLogoutMutation: GraphQLMutation {
    public static let operationName: String = "CustomerLogoutMutation"
    public static let operationDocument: ApolloAPI.OperationDocument = .init(
      definition: .init(
        #"mutation CustomerLogoutMutation { customerLogout }"#
      ))

    public init() {}

    public struct Data: BFFGraphAPI.SelectionSet {
      public let __data: DataDict
      public init(_dataDict: DataDict) { __data = _dataDict }

      public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.Mutation }
      public static var __selections: [ApolloAPI.Selection] { [
        .field("customerLogout", Bool.self),
      ] }

      /// Ends the session in the BFF and at the platform. The token stops working at once.
      public var customerLogout: Bool { __data["customerLogout"] }
    }
  }

}