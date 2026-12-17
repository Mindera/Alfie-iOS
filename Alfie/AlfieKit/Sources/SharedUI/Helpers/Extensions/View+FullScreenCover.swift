import SwiftUI

public extension View {
    func fullScreenCover(_ cover: Binding<AnyView?>) -> some View {
        fullScreenCover(
            isPresented: Binding(
                get: { cover.wrappedValue != nil },
                set: { if !$0 { cover.wrappedValue = nil } }
            )
        ) {
            cover.wrappedValue
        }
    }
}
