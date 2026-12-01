import Combine
import Foundation
import PDFKit
import UIKit
import UniformTypeIdentifiers

@MainActor
final class AnonymizerViewModel: ObservableObject {
    @Published private(set) var inputText = ""
    @Published private(set) var sourceInfo: InputSource?
    @Published private(set) var session: AnonymizationSession?
    @Published private(set) var isBusy = false
    @Published private(set) var isPreparingPDF = false
    @Published private(set) var redactedPDFURL: URL?
    @Published private(set) var pdfExportError: String?
    @Published var excludedEntities: [DetectedEntity] = []
    @Published var customTerms: [CustomEntityTerm] = []
    @Published var rehydrateInput = ""
    @Published var errorMessage: String?

    var baselineEntities: [DetectedEntity] = []
    private var sourcePDF: Data?
    private var reanalyzeTask: Task<Void, Never>?
    private var pdfExportTask: Task<Void, Never>?

    var canAnonymize: Bool {
        !isBusy && !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var canExportPDF: Bool {
        sourcePDF != nil && session?.entities.isEmpty == false
    }

    var canReviewEntities: Bool {
        session != nil
    }

    var hasAnyContent: Bool {
        !inputText.isEmpty || session != nil || !rehydrateInput.isEmpty
    }

    func editInput(_ text: String) {
        guard !isBusy, text != inputText else { return }
        cancelBackgroundTasks()
        clearRedactedPDFFile()
        inputText = text
        sourceInfo = nil
        sourcePDF = nil
        session = nil
        baselineEntities = []
        excludedEntities = []
        customTerms = []
    }

    func resetAll() {
        guard !isBusy else { return }
        cancelBackgroundTasks()
        clearRedactedPDFFile()
        inputText = ""
        rehydrateInput = ""
        sourceInfo = nil
        sourcePDF = nil
        session = nil
        baselineEntities = []
        excludedEntities = []
        customTerms = []
        errorMessage = nil
    }

    @discardableResult
    func pasteFromClipboard() -> Bool {
        guard !isBusy, let text = UIPasteboard.general.string,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        editInput(text)
        return true
    }

    @discardableResult
    func pasteRehydrateInput() -> Bool {
        guard !isBusy, let text = UIPasteboard.general.string,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        rehydrateInput = text
        return true
    }

    func anonymize() async {
        guard canAnonymize else { return }
        cancelBackgroundTasks()
        isBusy = true
        defer { isBusy = false }

        let text = inputText
        let baseline = await Self.analyze(text)
        baselineEntities = baseline.entities
        if excludedEntities.isEmpty && customTerms.isEmpty {
            session = baseline
        } else {
            session = await Self.analyze(text, excluding: excludedEntities, additionalTerms: customTerms)
        }
        schedulePDFPreparation()
    }

    func importScreenshot(loadData: () async throws -> Data?) async {
        guard !isBusy else { return }
        cancelBackgroundTasks()
        isBusy = true
        defer { isBusy = false }

        do {
            guard let data = try await loadData() else { throw OCRError.noImage }
            let text = try await OCRService().recognizeText(in: data)
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                errorMessage = "Im Screenshot wurde kein Text erkannt."
                return
            }
            let result = await Self.analyze(text)
            try Task.checkCancellation()
            applyImportedDocument(text: text, result: result, source: .screenshot, pdfData: nil)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func importPDF(at url: URL) async {
        guard !isBusy else { return }
        cancelBackgroundTasks()
        isBusy = true
        defer { isBusy = false }

        do {
            let (data, pageCount, result) = try await Self.readPDF(at: url)
            try Task.checkCancellation()
            let fileName = url.deletingPathExtension().lastPathComponent
            let displayName = fileName.isEmpty ? "PDF-Dokument" : fileName
            applyImportedDocument(text: result.originalText, result: result,
                                  source: .pdf(name: displayName, pageCount: pageCount), pdfData: data)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func retryPDFExport() {
        schedulePDFPreparation()
    }

    func rehydrate(_ text: String, in session: AnonymizationSession) -> String {
        AnonymizerEngine().rehydrate(text, in: session)
    }

    func rehydrateCurrentInput() -> RehydrationResult? {
        guard let session else { return nil }
        let trimmed = rehydrateInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return AnonymizerEngine().rehydrateWithCount(trimmed, in: session)
    }

    func copyLocally(_ text: String) {
        UIPasteboard.general.setItems(
            [[UTType.utf8PlainText.identifier: text]],
            options: [.localOnly: true]
        )
    }

    func scheduleReanalyze() {
        let text = inputText
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let excluded = excludedEntities
        let terms = customTerms

        reanalyzeTask?.cancel()
        reanalyzeTask = Task {
            let updated = await Self.analyze(text, excluding: excluded, additionalTerms: terms)
            guard !Task.isCancelled else { return }
            self.session = updated
            self.schedulePDFPreparation()
        }
    }

    private func applyImportedDocument(text: String, result: AnonymizationSession, source: InputSource, pdfData: Data?) {
        clearRedactedPDFFile()
        inputText = text
        rehydrateInput = ""
        sourceInfo = source
        sourcePDF = pdfData
        excludedEntities = []
        customTerms = []
        baselineEntities = result.entities
        session = result
        schedulePDFPreparation()
    }

    private func schedulePDFPreparation() {
        pdfExportTask?.cancel()
        clearRedactedPDFFile()
        guard let sourcePDF, let entities = session?.entities, !entities.isEmpty else {
            isPreparingPDF = false
            return
        }
        isPreparingPDF = true
        pdfExportTask = Task {
            do {
                let data = try await Self.redactPDF(sourcePDF, entities: entities)
                guard !Task.isCancelled else { return }
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("PromptSafe-geschwaerzt-\(UUID().uuidString).pdf")
                try data.write(to: url, options: .atomic)
                self.redactedPDFURL = url
                self.pdfExportError = nil
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                self.pdfExportError = error.localizedDescription
            }
            self.isPreparingPDF = false
        }
    }

    private func cancelBackgroundTasks() {
        reanalyzeTask?.cancel()
        reanalyzeTask = nil
        pdfExportTask?.cancel()
        pdfExportTask = nil
        isPreparingPDF = false
    }

    private func clearRedactedPDFFile() {
        if let url = redactedPDFURL {
            try? FileManager.default.removeItem(at: url)
        }
        redactedPDFURL = nil
        pdfExportError = nil
    }

    private nonisolated static func analyze(_ text: String, excluding: [DetectedEntity] = [], additionalTerms: [CustomEntityTerm] = []) async -> AnonymizationSession {
        AnonymizerEngine().anonymize(text, excluding: excluding, additionalTerms: additionalTerms)
    }

    private nonisolated static func readPDF(at url: URL) async throws -> (Data, Int, AnonymizationSession) {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess { url.stopAccessingSecurityScopedResource() }
        }
        let data = try Data(contentsOf: url)
        guard let document = PDFDocument(data: data), !document.isLocked, document.pageCount > 0 else {
            throw PDFServiceError.documentNotReadable
        }
        let text = PDFService().extractText(from: document)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PDFServiceError.noTextFound
        }
        return (data, document.pageCount, AnonymizerEngine().anonymize(text))
    }

    private nonisolated static func redactPDF(_ data: Data, entities: [DetectedEntity]) async throws -> Data {
        guard let document = PDFDocument(data: data) else {
            throw PDFServiceError.documentNotReadable
        }
        let rects = try PDFService().redactionRects(for: entities.map(\.value), in: document)
        return try PDFRedactionExporter().redactedPDFData(from: document, redactionRects: rects)
    }
}
