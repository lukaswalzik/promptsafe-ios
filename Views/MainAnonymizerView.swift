import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

@MainActor
struct MainAnonymizerView: View {
    @EnvironmentObject private var model: AnonymizerViewModel
    @State private var photo: PhotosPickerItem?
    @State private var isImportingPDF = false
    @State private var isReviewingEntities = false
    @State private var copied = false
    @State private var redactedPDFURL: URL?

    var body: some View {
        NavigationStack {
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
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Schwärzen")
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
        .fileImporter(isPresented: $isImportingPDF, allowedContentTypes: [UTType.pdf]) { result in
            switch result {
            case .success(let url):
                Task { await model.importPDF(at: url) }
            case .failure(let error):
                model.errorMessage = error.localizedDescription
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
            Text("Originaltext")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            ZStack(alignment: .topLeading) {
                TextEditor(text: Binding(get: { model.inputText }, set: model.editInput))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 160)
                    .accessibilityLabel("Originaltext")
                if model.inputText.isEmpty {
                    Text("Sensiblen Text hier einfügen oder Dokument importieren…")
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .padding(6)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.35), lineWidth: 1))

            HStack(spacing: 12) {
                Button {
                    model.pasteFromClipboard()
                } label: {
                    Label("Aus Zwischenablage einsetzen", systemImage: "doc.on.clipboard")
                }
                .buttonStyle(.bordered)
                .disabled(!model.canPasteFromClipboard)
                Spacer()
                Button {
                    model.editInput("")
                } label: {
                    Label("Leeren", systemImage: "xmark.circle.fill")
                }
                .buttonStyle(.bordered)
                .disabled(model.inputText.isEmpty)
            }

            HStack(spacing: 12) {
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Screenshot", systemImage: "photo")
                }
                .buttonStyle(.bordered)
                Button {
                    isImportingPDF = true
                } label: {
                    Label("PDF", systemImage: "doc")
                }
                .buttonStyle(.bordered)
            }

            Button {
                Task { await model.anonymize() }
            } label: {
                Label("Jetzt anonymisieren", systemImage: "shield.lefthalf.filled")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!model.canAnonymize)

            if model.canReviewEntities {
                Button {
                    isReviewingEntities = true
                } label: {
                    Label("Begriffe prüfen", systemImage: "list.bullet.clipboard")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        .disabled(model.isBusy)
    }

    private func resultCard(_ session: AnonymizationSession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Anonymisierter Text")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            Text(PlaceholderStyling.highlightedText(session.anonymizedText, entities: session.entities))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 10))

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
                Label(copied ? "Kopiert!" : "Kopieren", systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            if let url = redactedPDFURL {
                ShareLink(item: url, subject: Text("Geschwärztes PDF")) {
                    Label("Geschwärztes PDF teilen", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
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
