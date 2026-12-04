// @generated
// This file was automatically generated and should not be edited.

@_exported import ApolloAPI

public extension BFFGraphAPI {
  class CustomerLoginMethodQuery: GraphQLQuery {
    public static let operationName: String = "CustomerLoginMethodQuery"
    public static let operationDocument: ApolloAPI.OperationDocument = .init(
      definition: .init(
        #"query CustomerLoginMethodQuery { customerLoginMethod }"#
      ))

    public init() {}

    public struct Data: BFFGraphAPI.SelectionSet {
      public let __data: DataDict
      public init(_dataDict: DataDict) { __data = _dataDict }

      public static var __parentType: any ApolloAPI.ParentType { BFFGraphAPI.Objects.Query }
      public static var __selections: [ApolloAPI.Selection] { [
        .field("customerLoginMethod", GraphQLEnum<BFFGraphAPI.CustomerLoginMethod>.self),
      ] }

      /// Which login to show: HOSTED (customerLoginStart) or PASSWORD (customerLoginWithPassword).
      public var customerLoginMethod: GraphQLEnum<BFFGraphAPI.CustomerLoginMethod> { __data["customerLoginMethod"] }
    }
  }

}