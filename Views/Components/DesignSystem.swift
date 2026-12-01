import SwiftUI

enum PromptSafeTheme {
    static let brandAccent = Color(red: 0.34, green: 0.34, blue: 0.92)
    static let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.29, green: 0.27, blue: 0.85),
            Color(red: 0.16, green: 0.48, blue: 0.96)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let successGradient = LinearGradient(
        colors: [
            Color(red: 0.08, green: 0.64, blue: 0.42),
            Color(red: 0.13, green: 0.74, blue: 0.50)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let cardRadius: CGFloat = 18
    static let fieldRadius: CGFloat = 12
}

struct CardStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PromptSafeTheme.cardRadius, style: .continuous)
        content
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: shape)
            .overlay(
                shape.stroke(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.06), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0 : 0.045), radius: 10, x: 0, y: 4)
    }
}

struct EditorBoxStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var isFocused: Bool = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PromptSafeTheme.fieldRadius, style: .continuous)
        let fillColor = colorScheme == .dark
            ? Color(uiColor: .tertiarySystemGroupedBackground)
            : Color(uiColor: .systemBackground)
        let strokeColor = isFocused
            ? PromptSafeTheme.brandAccent.opacity(0.65)
            : Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.09)

        content
            .background(fillColor, in: shape)
            .overlay(shape.stroke(strokeColor, lineWidth: isFocused ? 1.5 : 1))
    }
}

extension View {
    func cardStyle() -> some View {
        modifier(CardStyle())
    }

    func editorBoxStyle(isFocused: Bool = false) -> some View {
        modifier(EditorBoxStyle(isFocused: isFocused))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var isSuccess: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration, isSuccess: isSuccess)
    }

    private struct PrimaryButtonBody: View {
        @Environment(\.isEnabled) private var isEnabled
        let configuration: Configuration
        let isSuccess: Bool

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            configuration.label
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    isSuccess ? PromptSafeTheme.successGradient : PromptSafeTheme.brandGradient,
                    in: shape
                )
                .shadow(
                    color: (isSuccess ? Color.green : PromptSafeTheme.brandAccent)
                        .opacity(isEnabled ? 0.28 : 0),
                    radius: 8,
                    x: 0,
                    y: 4
                )
                .opacity(isEnabled ? (configuration.isPressed ? 0.88 : 1.0) : 0.45)
                .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
                .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonBody(configuration: configuration)
    }

    private struct SecondaryButtonBody: View {
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var colorScheme
        let configuration: Configuration

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            let fillColor = colorScheme == .dark
                ? Color(uiColor: .tertiarySystemGroupedBackground)
                : Color(uiColor: .systemBackground)

            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(colorScheme == .dark ? Color.white : PromptSafeTheme.brandAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(fillColor, in: shape)
                .overlay(
                    shape.stroke(
                        PromptSafeTheme.brandAccent.opacity(colorScheme == .dark ? 0.35 : 0.22),
                        lineWidth: 1
                    )
                )
                .opacity(isEnabled ? (configuration.isPressed ? 0.72 : 1.0) : 0.45)
                .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
                .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
        }
    }
}

struct CompactChipButtonStyle: ButtonStyle {
    var tint: Color = PromptSafeTheme.brandAccent

    func makeBody(configuration: Configuration) -> some View {
        CompactChipBody(configuration: configuration, tint: tint)
    }

    private struct CompactChipBody: View {
        @Environment(\.isEnabled) private var isEnabled
        let configuration: Configuration
        let tint: Color

        var body: some View {
            configuration.label
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(tint.opacity(0.12), in: Capsule())
                .opacity(isEnabled ? (configuration.isPressed ? 0.65 : 1.0) : 0.4)
        }
    }
}

struct ShareLinkButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: URL
    let subject: Text
    @ViewBuilder let label: () -> Label

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let fillColor = colorScheme == .dark
            ? Color(uiColor: .tertiarySystemGroupedBackground)
            : Color(uiColor: .systemBackground)

        ShareLink(item: item, subject: subject) {
            label()
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(colorScheme == .dark ? Color.white : PromptSafeTheme.brandAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(fillColor, in: shape)
                .overlay(
                    shape.stroke(
                        PromptSafeTheme.brandAccent.opacity(colorScheme == .dark ? 0.35 : 0.22),
                        lineWidth: 1
                    )
                )
        }
    }
}
