import SwiftUI
import UIKit

@MainActor
struct RehydrateView: View {
    @EnvironmentObject private var model: AnonymizerViewModel
    @State private var response = ""
    @State private var restored: String?
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let session = model.session {
                        responseCard
                        Button {
                            restored = model.rehydrate(response, in: session)
                            copied = false
                        } label: {
                            Label("Rückübersetzen", systemImage: "arrow.uturn.backward.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isBusy)
                        if let restored {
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
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Rückübersetzen")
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
                    Label("Einfügen", systemImage: "doc.on.clipboard")
                }
                .buttonStyle(.bordered)
                .disabled(model.isBusy || (UIPasteboard.general.string?.isEmpty ?? true))
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $response)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 160)
                    .accessibilityLabel("KI-Antwort mit Platzhaltern")
                    .onChange(of: response) { _ in
                        restored = nil
                        copied = false
                    }
                if response.isEmpty {
                    Text("KI-Antwort mit Platzhaltern hier einfügen…")
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .padding(6)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.35), lineWidth: 1))
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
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
            Button {
                model.copyLocally(text)
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                copied = true
            } label: {
                Label(copied ? "Kopiert!" : "Klartext kopieren", systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var hintCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Noch keine Anonymisierung vorhanden")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text("Anonymisiere zuerst einen Text im Tab „Schwärzen“. Die KI-Antwort fügst du hier ein und übersetzt sie mit einem Tap zurück.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}
