import SharedUI
import SwiftUI

struct ChipsDemoView: View {
    @State private var isLarge = false
    @State private var isDisabled = false
    @State private var isSelected = false
    @State private var isCloseable = false
    @State private var counterValue: Int? = 1

    var body: some View {
        VStack(spacing: theme.sizing.spacingSpacingMd) {
            DemoHelper.demoSectionHeader(title: "Chips")
                .padding(.bottom, theme.sizing.spacingSpacingXl)
            VStack(spacing: theme.sizing.spacingSpacingNone) {
                Spacer()
                Chip(
                    configuration: .init(
                        type: isLarge ? .large : .small,
                        label: "Label",
                        counter: counterValue,
                        showCloseButton: isCloseable,
                        isDisabled: $isDisabled,
                        isSelected: $isSelected
                    ) { }
                )
                Spacer()
            }
            .frame(height: 50)
            .padding(.bottom, theme.sizing.spacingSpacingXl)
            DemoHelper.demoSectionHeader(title: "Options")
            ThemedToggleView(isOn: $isLarge) { Text.build(theme.font.body.small("Large")) }
            ThemedToggleView(isOn: $isCloseable) { Text.build(theme.font.body.small("Closeable")) }
            ThemedToggleView(isOn: $isDisabled) { Text.build(theme.font.body.small("Disabled")) }
            ThemedToggleView(isOn: $isSelected) { Text.build(theme.font.body.small("Selected")) }

            DemoHelper.demoSectionHeader(title: "Counter")
                .padding(.top, 20)

            VStack(spacing: 20) {
                HStack {
                    Spacer()
                    ThemedButton(text: "Toggle") {
                        if counterValue != nil {
                            counterValue = nil
                        } else {
                            counterValue = 1
                        }
                    }

                    Spacer()
                    ThemedButton(text: "Max") { counterValue = 100 }
                    Spacer()
                    ThemedButton(text: "Min") { counterValue = 0 }
                    Spacer()
                }
                HStack {
                    Spacer()
                    ThemedButton(text: "Increase") {
                        if let currentValue = counterValue {
                            counterValue = min(currentValue + 1, 100)
                        } else {
                            counterValue = 0
                        }
                    }
                    Spacer()
                    ThemedButton(text: "Decrease") {
                        if let currentValue = counterValue {
                            counterValue = max(currentValue - 1, 0)
                        }
                    }
                    Spacer()
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, theme.sizing.spacingSpacingMd)
        .onChange(of: isSelected) { _, newValue in
            if newValue {
                isDisabled = false
            }
        }
        .onChange(of: isDisabled) { _, newValue in
            if newValue {
                isSelected = false
            }
        }
    }
}

#Preview {
    ChipsDemoView()
}
