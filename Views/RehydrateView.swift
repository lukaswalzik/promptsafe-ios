import SwiftUI
import UIKit

@MainActor
struct RehydrateView: View {
    @EnvironmentObject private var model: AnonymizerViewModel
    let onSwitchToAnonymize: () -> Void

    @FocusState private var isResponseFocused: Bool
    @State private var copied = false
    @State private var copyResetTask: Task<Void, Never>?
    @State private var clipboardEmptyHint = false
    @State private var clipboardHintTask: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let session = model.session {
                    sessionBanner(session)
                    responseCard
                    if let result = model.rehydrateCurrentInput() {
                        resultCard(result)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                } else {
                    hintCard
                }
            }
            .frame(maxWidth: 680)
            .padding(.horizontal)
            .padding(.top, 4)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") {
                    isResponseFocused = false
                }
                .fontWeight(.semibold)
            }
        }
        .onChange(of: model.rehydrateInput) { _ in
            copied = false
            copyResetTask?.cancel()
        }
    }

    private func sessionBanner(_ session: AnonymizationSession) -> some View {
        let uniqueCount = Set(session.entities.map(\.placeholder)).count
        let subtitle = uniqueCount == 0
            ? "Keine Platzhalter in dieser Sitzung"
            : (uniqueCount == 1 ? "1 Platzhalter bereit zur Rückübersetzung" : "\(uniqueCount) Platzhalter bereit zur Rückübersetzung")

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "key.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PromptSafeTheme.brandAccent)
                Text(subtitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            if !session.entities.isEmpty {
                PlaceholderChipsView(entities: session.entities)
            }
        }
        .cardStyle()
    }

    private var responseCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("KI-Antwort")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    if !model.pasteRehydrateInput() {
                        showClipboardEmptyHint()
                    }
                } label: {
                    Label(clipboardEmptyHint ? "Leer" : "Einfügen", systemImage: "doc.on.clipboard")
                }
                .buttonStyle(CompactChipButtonStyle(tint: clipboardEmptyHint ? .secondary : PromptSafeTheme.brandAccent))
                .disabled(model.isBusy)

                if !model.rehydrateInput.isEmpty {
                    Button {
                        model.rehydrateInput = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("KI-Antwort leeren")
                }
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $model.rehydrateInput)
                    .focused($isResponseFocused)
                    .scrollContentBackground(.hidden)
                    .font(.callout.monospaced())
                    .frame(minHeight: 150)
                    .accessibilityLabel("KI-Antwort mit Platzhaltern")
                if model.rehydrateInput.isEmpty {
                    Text("KI-Antwort mit Platzhaltern wie [PERSON_1] hier einfügen …")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .padding(8)
            .editorBoxStyle(isFocused: isResponseFocused)
        }
        .cardStyle()
    }

    private func resultCard(_ result: RehydrationResult) -> some View {
        let tint: Color = result.replacedCount > 0 ? .green : .orange
        let badgeText = result.replacedCount == 0
            ? "Keine bekannten Platzhalter gefunden"
            : (result.replacedCount == 1 ? "1 Platzhalter ersetzt" : "\(result.replacedCount) Platzhalter ersetzt")

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Klartext")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: result.replacedCount > 0 ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                        .font(.caption2.weight(.semibold))
                    Text(badgeText)
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(tint)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(tint.opacity(0.14), in: Capsule())
            }

            Text(verbatim: result.text)
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .textSelection(.enabled)
                .editorBoxStyle()

            Button {
                copyPlaintext(result.text)
            } label: {
                Label(copied ? "In Zwischenablage kopiert!" : "Klartext kopieren",
                      systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
            }
            .buttonStyle(PrimaryButtonStyle(isSuccess: copied))
            .animation(.easeInOut(duration: 0.2), value: copied)
        }
        .cardStyle()
    }

    private var hintCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(PromptSafeTheme.brandAccent.opacity(0.14))
                        .frame(width: 44, height: 44)
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.title2)
                        .foregroundStyle(PromptSafeTheme.brandAccent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Noch keine Sitzung aktiv")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text("So funktioniert die Rückübersetzung:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                stepHint(number: "1", text: "Text, Screenshot oder PDF unter „1. Schwärzen“ anonymisieren.")
                stepHint(number: "2", text: "Anonymisierten Text in ChatGPT, Claude & Co. verwenden.")
                stepHint(number: "3", text: "KI-Antwort hier einfügen – echte Daten werden lokal wieder eingesetzt.")
            }

            Button {
                onSwitchToAnonymize()
            } label: {
                Label("Zu 1. Schwärzen", systemImage: "shield.lefthalf.filled")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func stepHint(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.weight(.bold))
                .foregroundStyle(PromptSafeTheme.brandAccent)
                .frame(width: 22, height: 22)
                .background(PromptSafeTheme.brandAccent.opacity(0.14), in: Circle())
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func copyPlaintext(_ text: String) {
        model.copyLocally(text)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        copied = true
        copyResetTask?.cancel()
        copyResetTask = Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            copied = false
        }
    }

    private func showClipboardEmptyHint() {
        clipboardEmptyHint = true
        clipboardHintTask?.cancel()
        clipboardHintTask = Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            clipboardEmptyHint = false
        }
    }
}
