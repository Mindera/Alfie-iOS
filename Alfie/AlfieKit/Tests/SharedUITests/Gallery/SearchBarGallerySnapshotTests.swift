import SnapshotTesting
import SwiftUI
import TestUtils
import XCTest
@testable import SharedUI

final class SearchBarGallerySnapshotTests: XCTestCase {
    private let isRecording = false

    func test_light_search_bar_renders_placeholder() {
        assertSnapshot(of: searchBar(style: .light).embededInContainer(height: 100),
                       as: .defaultImage(),
                       record: isRecording)
    }

    // The text cursor blinks off wall-clock time; the precision allowance covers its few pixels only.
    func test_focused_search_bar_shows_focus_placeholder_and_cancel() throws {
        let window = hostedInKeyWindow(searchBar(style: .light))

        try focusTextField(in: window)

        assertSnapshot(of: window, as: .defaultImage(precision: 0.999), record: isRecording)
    }

    private func searchBar(style: ThemedSearchBarView.Style) -> some View {
        ThemedSearchBarView(
            searchText: .constant(""),
            placeholder: "Search Alfie",
            placeholderOnFocus: "What are you looking for?",
            style: style,
            dismissConfiguration: .init(type: .cancel(title: "Cancel"))
        )
        .padding(16)
    }

    private func hostedInKeyWindow(_ view: some View) -> UIWindow {
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow()
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = UIHostingController(
            rootView: view
                .ignoresSafeArea(.keyboard)
                .transaction { $0.disablesAnimations = true }
        )
        window.makeKeyAndVisible()
        addTeardownBlock { window.isHidden = true }
        window.layoutIfNeeded()
        return window
    }

    // Focus is taken synchronously, never awaited: the bar's own auto-focus lands from a task, over a
    // second late on a busy CI runner.
    private func focusTextField(
        in window: UIWindow,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let textField = try XCTUnwrap(Self.textField(in: window), file: file, line: line)
        // A Simulator with "Connect Hardware Keyboard" on never shows the software keyboard; an empty
        // input view gives every machine that same keyboard-less layout.
        textField.inputView = UIView(frame: .zero)
        XCTAssertTrue(textField.becomeFirstResponder(), file: file, line: line)
        window.layoutIfNeeded()
    }

    private static func textField(in view: UIView) -> UITextField? {
        if let textField = view as? UITextField { return textField }
        return view.subviews.lazy.compactMap { textField(in: $0) }.first
    }
}
