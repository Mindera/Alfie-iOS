import SharedUI
import SwiftUI

struct ToolbarDemoView: View {
    private enum ToolbarRightButtonMode: String, CaseIterable {
        case singleIcon = "Single Icon"
        case singleText = "Single Text"
        case multiIcon = "Multiple Icon"
        case multiText = "Multiple Text"
        case multiMixed = "Multiple Mixed"
        case hidden = "None"

        var isIcon: Bool {
            [.singleIcon, .multiIcon, .multiMixed].contains(self)
        }

        var isText: Bool {
            [.singleText, .multiText].contains(self)
        }

        var isMulti: Bool {
            [.multiIcon, .multiText, .multiMixed].contains(self)
        }
    }

    private enum ToolbarLeftButtonMode: String, CaseIterable {
        case singleIcon = "Single Icon"
        case multiIcon = "Multiple Icon"
        case multiMixed = "Multiple Mixed"

        var isIcon: Bool {
            [.singleIcon, .multiIcon, .multiMixed].contains(self)
        }

        var isMulti: Bool {
            [.multiIcon, .multiMixed].contains(self)
        }
    }

    @State private var showLogo = true
    @State private var alwaysShowDivider = true
    @State private var darkMode = false
    @State private var leftAlign = false
    @State private var rightMode: ToolbarRightButtonMode? = .multiIcon
    @State private var leftMode: ToolbarLeftButtonMode? = .singleIcon

    var body: some View {
        ScrollView {
            VStack(spacing: theme.sizing.spacingSpacingMd) {
                DemoHelper.demoHeader(title: "Catalogue App")
                    .padding(.vertical, theme.sizing.spacingSpacing2xs)

                DemoHelper.demoSectionHeader(title: "Title Header")
                    .padding(.bottom, theme.sizing.spacingSpacingMd)

                DemoHelper.demoSectionHeader(title: "Title")

                ThemedToggleView(isOn: $showLogo) { Text.build(theme.font.body.small("Show logo")) }

                ThemedToggleView(isOn: $leftAlign) { Text.build(theme.font.body.small("Show nav title")) }

                ThemedToggleView(isOn: $alwaysShowDivider, isDisabled: $darkMode) {
                    Text.build(theme.font.body.small("Always show divider"))
                }

                ThemedToggleView(isOn: $darkMode) { Text.build(theme.font.body.small("Dark mode")) }

                DemoHelper.demoSectionHeader(title: "Controls (Left / Right)")
                    .padding(.top, theme.sizing.spacingSpacingMd)

                HStack(alignment: .top, spacing: theme.sizing.spacingSpacingNone) {
                    RadioButtonList(
                        values: ToolbarLeftButtonMode.allCases,
                        disabledValues: .constant([]),
                        selectedValue: $leftMode,
                        verticalSpacing: theme.sizing.spacingSpacingLg
                    )

                    Spacer()

                    RadioButtonList(
                        values: ToolbarRightButtonMode.allCases,
                        disabledValues: .constant([]),
                        selectedValue: $rightMode,
                        verticalSpacing: theme.sizing.spacingSpacingLg
                    )
                }

                Spacer()
            }
            .padding(.horizontal, theme.sizing.spacingSpacingMd)
        }
        .toolbar {
            leadingToolbarContent
            principalToolbarContent
            trailingToolbarContent
        }
        .modifier(ThemedToolbarModifier(showDivider: alwaysShowDivider))
        .onChange(of: leftAlign) { _, newValue in
            if newValue {
                showLogo = false
            }
        }
        .onChange(of: showLogo) { _, newValue in
            if newValue {
                leftAlign = false
            }
        }
        .onChange(of: darkMode) { _, newValue in
            if newValue {
                alwaysShowDivider = true
            }
        }
    }

    private var leadingToolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            if leftAlign {
                ThemedToolbarTitle(
                    style: .leftText("Alfie"),
                    tint: !darkMode ? theme.color.contentContentPrimary : theme.color.contentContentInvertedPrimary
                )
            } else {
                if let mode = leftMode, mode.isMulti {
                    ThemedToolbarButton(
                        icon: mode.isIcon && mode != .multiMixed ? .store : nil,
                        text: mode == .multiMixed ? "Shop" : nil,
                        tint: darkMode ? theme.color.contentContentInvertedPrimary : theme.color.contentContentPrimary
                    ) {}
                }
            }
        }
    }

    private var principalToolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            if leftAlign {
                Spacer()
            } else {
                ThemedToolbarTitle(
                    style: showLogo ? .logo : .text("Alfie"),
                    tint: darkMode ? theme.color.contentContentInvertedPrimary : theme.color.contentContentPrimary
                )
            }
        }
    }

    private var trailingToolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if let mode = rightMode, mode != .hidden {
                ThemedToolbarButton(
                    icon: mode.isIcon ? .bag : nil,
                    text: mode.isText ? "Bag" : nil,
                    tint: darkMode ? theme.color.contentContentInvertedPrimary : theme.color.contentContentPrimary
                ) {}

                if mode.isMulti {
                    ThemedToolbarButton(
                        icon: mode.isIcon && mode != .multiMixed ? .help : nil,
                        text: mode.isText || mode == .multiMixed ? "Help" : nil,
                        tint: darkMode ? theme.color.contentContentInvertedPrimary : theme.color.contentContentPrimary
                    ) {}
                }
            }
        }
    }
}

#Preview {
    ToolbarDemoView()
}
