import SwiftUI

/// Presents a screen (pass an `AnyView`) or dismisses it (pass `nil`) in the caller's modal cover.
public typealias PresentCover = (AnyView?) -> Void
