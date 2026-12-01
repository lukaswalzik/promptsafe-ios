import SwiftUI
import UIKit

@MainActor
struct RehydrateView: View {
    @EnvironmentObject private var model: AnonymizerViewModel
    @State private var response = ""
    @State private var copied = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let session = model.session {
                    responseCard
                    if let restored = restoredText(for: session) {
                        resultCard(restored)
                    }
                } else {
                    hintCard
                }
            }
            .frame(maxWidth: 680)
            .padding()
            .frame(maxWidth: .infinity)
        }
    }

    private var responseCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("KI-Antwort")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    if let text = UIPasteboard.general.string {
                        response = text
                    }
                } label: {
                    Label("KI-Antwort einfügen", systemImage: "doc.on.clipboard")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(model.isBusy || (UIPasteboard.general.string?.isEmpty ?? true))
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $response)
                    .scrollContentBackground(.hidden)
                    .font(.body.monospaced())
                    .frame(minHeight: 160)
                    .accessibilityLabel("KI-Antwort mit Platzhaltern")
                    .onChange(of: response) { _ in
                        copied = false
                    }
                if response.isEmpty {
                    Text("KI-Antwort mit Platzhaltern hier einfügen…")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .padding(6)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.1), lineWidth: 1))
        }
        .cardStyle()
    }

    private func restoredText(for session: AnonymizationSession) -> String? {
        let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return model.rehydrate(trimmed, in: session)
    }

    private func resultCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Klartext")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.1), lineWidth: 1))
            Button {
                model.copyLocally(text)
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                copied = true
            } label: {
                Label(copied ? "Kopiert!" : "Klartext kopieren",
                      systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
            }
            .buttonStyle(PrimaryButtonStyle())
            .animation(.easeInOut(duration: 0.2), value: copied)
        }
        .cardStyle()
    }

    private var hintCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Noch keine Anonymisierung vorhanden")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text("Anonymisiere zuerst einen Text unter „1. Schwärzen“. Die KI-Antwort fügst du hier ein – der Klartext erscheint sofort.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}
