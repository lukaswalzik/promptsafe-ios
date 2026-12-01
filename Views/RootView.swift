import SwiftUI

@MainActor
struct RootView: View {
    @EnvironmentObject private var model: AnonymizerViewModel
    @Namespace private var stepNamespace
    @State private var step = 0

    var body: some View {
        VStack(spacing: 12) {
            header
            stepSwitcher
                .padding(.horizontal)

            Group {
                if step == 0 {
                    MainAnonymizerView(onSwitchToRehydrate: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            step = 1
                        }
                    })
                } else {
                    RehydrateView(onSwitchToAnonymize: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            step = 0
                        }
                    })
                }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .onOpenURL { url in
            guard url.pathExtension.lowercased() == "pdf" else { return }
            step = 0
            Task { await model.importPDF(at: url) }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(PromptSafeTheme.brandGradient)
                    .frame(width: 44, height: 44)
                    .shadow(color: PromptSafeTheme.brandAccent.opacity(0.32), radius: 6, x: 0, y: 3)
                Image(systemName: "shield.checkerboard")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("PromptSafe")
                    .font(.title3.weight(.bold))
                HStack(spacing: 4) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .bold))
                    Text("100 % Lokal & Offline")
                        .font(.caption2.weight(.semibold))
                }
                .foregroundStyle(.green)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.green.opacity(0.14), in: Capsule())
            }

            Spacer()

            if model.hasAnyContent {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        model.resetAll()
                        step = 0
                    }
                } label: {
                    Label("Neu", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(CompactChipButtonStyle(tint: .secondary))
                .disabled(model.isBusy)
                .accessibilityLabel("Alles zurücksetzen")
            }
        }
        .padding(.horizontal)
        .padding(.top, 10)
    }

    private var stepSwitcher: some View {
        HStack(spacing: 4) {
            stepTab(index: 0, title: "1. Schwärzen", icon: "shield.lefthalf.filled", showDot: false)
            stepTab(index: 1, title: "2. Rückübersetzen", icon: "arrow.uturn.backward", showDot: model.session != nil && step == 0)
        }
        .padding(4)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func stepTab(index: Int, title: String, icon: String, showDot: Bool) -> some View {
        let isSelected = step == index
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                step = index
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                if showDot {
                    Circle()
                        .fill(PromptSafeTheme.brandAccent)
                        .frame(width: 6, height: 6)
                }
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(PromptSafeTheme.brandGradient)
                        .matchedGeometryEffect(id: "activeStep", in: stepNamespace)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
