import SwiftUI

@MainActor
struct RehydrateView: View {
    let session: AnonymizationSession
    let model: AnonymizerViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var response = ""
    @State private var restored: String?
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("KI-Antwort mit Platzhaltern")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    TextEditor(text: $response)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 160)
                        .padding(6)
                        .background(Color(uiColor: .secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityLabel("KI-Antwort mit Platzhaltern")
                        .onChange(of: response) { _ in
                            restored = nil
                            copied = false
                        }

                    Button("Rückübersetzen") {
                        restored = model.rehydrate(response, in: session)
                        copied = false
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if let restored {
                        Text("Klartext")
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, 12)
                        Text(verbatim: restored)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color(uiColor: .secondarySystemGroupedBackground),
                                        in: RoundedRectangle(cornerRadius: 12))

                        Button {
                            model.copyLocally(restored)
                            copied = true
                        } label: {
                            Label(copied ? "Kopiert" : "Klartext kopieren",
                                  systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .frame(maxWidth: 680)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Rückübersetzen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}
