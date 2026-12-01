import PhotosUI
import SwiftUI
import UIKit

@MainActor
struct MainAnonymizerView: View {
    @EnvironmentObject private var model: AnonymizerViewModel
    @State private var photo: PhotosPickerItem?
    @State private var isPickingPDF = false
    @State private var isReviewingEntities = false
    @State private var copied = false
    @State private var redactedPDFURL: URL?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                inputCard
                if model.isBusy {
                    ProgressView("Wird verarbeitet …")
                }
                if let session = model.session {
                    resultCard(session)
                }
            }
            .frame(maxWidth: 680)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .task(id: model.session?.id) {
            copied = false
            await prepareRedactedPDF()
        }
        .onChange(of: photo) { item in
            guard let item else { return }
            Task {
                await model.importScreenshot { try await item.loadTransferable(type: Data.self) }
                photo = nil
            }
        }
        .sheet(isPresented: $isPickingPDF) {
            PDFDocumentPicker { url in
                isPickingPDF = false
                Task { await model.importPDF(at: url) }
            }
        }
        .sheet(isPresented: $isReviewingEntities) {
            EntityReviewSheet(model: model)
        }
        .alert("Vorgang fehlgeschlagen", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Originaltext")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    model.pasteFromClipboard()
                } label: {
                    Label("Aus Zwischenablage einfügen", systemImage: "doc.on.clipboard")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!model.canPasteFromClipboard)
                Button {
                    model.editInput("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .disabled(model.inputText.isEmpty)
                .accessibilityLabel("Text leeren")
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: Binding(get: { model.inputText }, set: model.editInput))
                    .scrollContentBackground(.hidden)
                    .font(.body.monospaced())
                    .frame(minHeight: 160)
                    .accessibilityLabel("Originaltext")
                if model.inputText.isEmpty {
                    Text("Sensiblen Text hier einfügen oder Dokument importieren…")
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

            HStack(spacing: 12) {
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Screenshot", systemImage: "photo")
                }
                .buttonStyle(SecondaryButtonStyle())
                Button {
                    isPickingPDF = true
                } label: {
                    Label("PDF wählen", systemImage: "doc")
                }
                .buttonStyle(SecondaryButtonStyle())
            }

            Button {
                Task { await model.anonymize() }
            } label: {
                Label("Text anonymisieren", systemImage: "shield.lefthalf.filled")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!model.canAnonymize)
            .opacity(model.canAnonymize ? 1.0 : 0.5)
        }
        .cardStyle()
        .disabled(model.isBusy)
    }

    private func resultCard(_ session: AnonymizationSession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Anonymisierter Text")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !session.entities.isEmpty {
                    Text(entityCountText(session.entities.count))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.indigo, in: Capsule())
                }
                if model.canReviewEntities {
                    Button {
                        isReviewingEntities = true
                    } label: {
                        Text("Anpassen")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            Text(PlaceholderStyling.highlightedText(session.anonymizedText, entities: session.entities))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.1), lineWidth: 1))

            if session.entities.isEmpty {
                Text("Keine sensiblen Stellen erkannt.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                PlaceholderChipsView(entities: session.entities)
            }

            Button {
                copyToClipboard(session.anonymizedText)
            } label: {
                Label(copied ? "Kopiert!" : "Anonymisierten Text kopieren",
                      systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
            }
            .buttonStyle(PrimaryButtonStyle())
            .animation(.easeInOut(duration: 0.2), value: copied)

            if let url = redactedPDFURL {
                ShareLinkButton(item: url, subject: Text("Geschwärztes PDF")) {
                    Label("Geschwärztes PDF teilen", systemImage: "square.and.arrow.up")
                }
            }
        }
        .cardStyle()
    }

    private func entityCountText(_ count: Int) -> String {
        count == 1 ? "1 Begriff geschwärzt" : "\(count) Begriffe geschwärzt"
    }

    private func copyToClipboard(_ text: String) {
        model.copyLocally(text)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        copied = true
    }

    private func prepareRedactedPDF() async {
        guard model.canExportPDF,
              let data = await model.makeRedactedPDF() else {
            redactedPDFURL = nil
            return
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PromptSafe-geschwaerzt-\(UUID().uuidString).pdf")
        try? data.write(to: url, options: .atomic)
        redactedPDFURL = url
    }
}
