import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct MainAnonymizerView: View {
    @StateObject private var model = AnonymizerViewModel()
    @State private var photo: PhotosPickerItem?
    @State private var isImportingPDF = false
    @State private var isExportingPDF = false
    @State private var exportDocument: RedactedPDFDocument?
    @State private var rehydrateSession: AnonymizationSession?
    @State private var copiedSessionID: UUID?
    @State private var isReviewingEntities = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    inputSection
                    if model.isBusy {
                        ProgressView("Wird verarbeitet …")
                    }
                    if let session = model.session {
                        resultSection(session)
                    }
                }
                .frame(maxWidth: 680)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("PromptSafe")
            .background(Color(uiColor: .systemGroupedBackground))
        }
        .onChange(of: photo) { item in
            guard let item else { return }
            Task {
                await model.importScreenshot { try await item.loadTransferable(type: Data.self) }
                photo = nil
            }
        }
        .fileImporter(isPresented: $isImportingPDF, allowedContentTypes: [.pdf]) { result in
            switch result {
            case .success(let url):
                Task { await model.importPDF(at: url) }
            case .failure(let error):
                model.errorMessage = error.localizedDescription
            }
        }
        .fileExporter(isPresented: $isExportingPDF, document: exportDocument,
                      contentType: .pdf, defaultFilename: "Geschwärzt") { result in
            if case .failure(let error) = result {
                model.errorMessage = error.localizedDescription
            }
        }
        .onChange(of: isExportingPDF) { presented in
            if !presented { exportDocument = nil }
        }
        .sheet(item: $rehydrateSession) { session in
            RehydrateView(session: session, model: model)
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

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Originaltext")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            TextEditor(text: Binding(get: { model.inputText }, set: model.editInput))
                .scrollContentBackground(.hidden)
                .frame(minHeight: 160)
                .padding(6)
                .background(Color(uiColor: .secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Originaltext")

            ViewThatFits(in: .horizontal) {
                HStack { importButtons }
                VStack(alignment: .leading) { importButtons }
            }

            Button {
                Task { await model.anonymize() }
            } label: {
                Label("Anonymisieren", systemImage: "shield.lefthalf.filled")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!model.canAnonymize)
        }
        .disabled(model.isBusy)
    }

    @ViewBuilder
    private var importButtons: some View {
        PhotosPicker(selection: $photo, matching: .images) {
            Label("Screenshot", systemImage: "photo")
        }
        .buttonStyle(.bordered)
        Button {
            isImportingPDF = true
        } label: {
            Label("PDF importieren", systemImage: "doc")
        }
        .buttonStyle(.bordered)
    }

    private func resultSection(_ session: AnonymizationSession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Anonymisierter Text")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: session.anonymizedText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(uiColor: .secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 12))

            if session.entities.isEmpty {
                Text("Keine sensiblen Stellen erkannt.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                placeholderChips(session.entities)
            }

            if model.canReviewEntities {
                Button {
                    isReviewingEntities = true
                } label: {
                    Label("Erkannte Begriffe prüfen", systemImage: "list.bullet.clipboard")
                }
                .buttonStyle(.bordered)
            }

            Button {
                model.copyLocally(session.anonymizedText)
                copiedSessionID = session.id
            } label: {
                let copied = copiedSessionID == session.id
                Label(copied ? "Kopiert" : "Text kopieren", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(.borderedProminent)

            if !session.entities.isEmpty {
                Button {
                    rehydrateSession = session
                } label: {
                    Label("KI-Antwort rückübersetzen", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.bordered)
            }

            if model.canExportPDF {
                Button {
                    Task {
                        if let data = await model.makeRedactedPDF() {
                            exportDocument = RedactedPDFDocument(data: data)
                            isExportingPDF = true
                        }
                    }
                } label: {
                    Label("Geschwärztes PDF exportieren", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                Text("Der Export schwärzt erkannte Stellen im extrahierbaren PDF-Text. Bilder im PDF werden nicht auf Text geprüft.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .disabled(model.isBusy)
    }

    private func placeholderChips(_ entities: [DetectedEntity]) -> some View {
        let placeholders = entities.reduce(into: [String: EntityCategory]()) { result, entity in
            result[entity.placeholder] = entity.category
        }

        return ScrollView(.horizontal) {
            HStack {
                ForEach(placeholders.keys.sorted(), id: \.self) { placeholder in
                    if let category = placeholders[placeholder] {
                        Text(verbatim: placeholder)
                            .font(.caption.monospaced())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(chipColor(category).opacity(0.22), in: Capsule())
                            .accessibilityLabel("\(category.displayName), \(placeholder)")
                    }
                }
            }
        }
        .accessibilityLabel("Erkannte Platzhalter")
    }

    private func chipColor(_ category: EntityCategory) -> Color {
        switch category {
        case .person: return .blue
        case .iban: return .purple
        case .email: return .teal
        case .phone: return .green
        case .postalCode: return .orange
        case .date: return .pink
        case .fileNumber: return .indigo
        }
    }
}

private struct RedactedPDFDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.pdf]

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
