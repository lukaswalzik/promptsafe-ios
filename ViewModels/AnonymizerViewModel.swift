import Combine
import Foundation
import PDFKit
import UIKit
import UniformTypeIdentifiers

@MainActor
final class AnonymizerViewModel: ObservableObject {
    @Published private(set) var inputText = ""
    @Published private(set) var session: AnonymizationSession?
    @Published private(set) var isBusy = false
    @Published private(set) var excludedEntities: [DetectedEntity] = []
    @Published private(set) var customTerms: [CustomEntityTerm] = []
    @Published var errorMessage: String?

    private var sourcePDF: Data?

    var canAnonymize: Bool {
        !isBusy && !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var canExportPDF: Bool {
        !isBusy && sourcePDF != nil && session?.entities.isEmpty == false
    }

    var canReviewEntities: Bool {
        guard session != nil else { return false }
        return !(session?.entities.isEmpty ?? true) || !excludedEntities.isEmpty || !customTerms.isEmpty
    }

    func editInput(_ text: String) {
        guard !isBusy, text != inputText else { return }
        inputText = text
        session = nil
        sourcePDF = nil
        excludedEntities = []
        customTerms = []
    }

    var canPasteFromClipboard: Bool {
        !isBusy && !(UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    func pasteFromClipboard() {
        guard let text = UIPasteboard.general.string else { return }
        editInput(text)
    }

    func anonymize() async {
        guard canAnonymize else { return }
        isBusy = true
        defer { isBusy = false }
        session = await Self.analyze(inputText)
    }

    func importScreenshot(loadData: () async throws -> Data?) async {
        guard !isBusy else { return }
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
            inputText = text
            sourcePDF = nil
            session = result
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func importPDF(at url: URL) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }

        do {
            let (data, result) = try await Self.readPDF(at: url)
            try Task.checkCancellation()
            inputText = result.originalText
            sourcePDF = data
            session = result
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func makeRedactedPDF() async -> Data? {
        guard canExportPDF, let sourcePDF, let session else { return nil }
        isBusy = true
        defer { isBusy = false }

        do {
            return try await Self.redactPDF(sourcePDF, entities: session.entities)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func rehydrate(_ text: String, in session: AnonymizationSession) -> String {
        AnonymizerEngine().rehydrate(text, in: session)
    }

    func isEntityExcluded(_ entity: DetectedEntity) -> Bool {
        excludedEntities.contains { $0.category == entity.category && $0.value == entity.value }
    }

    func toggleEntityRedaction(_ entity: DetectedEntity) {
        if let index = excludedEntities.firstIndex(where: { $0.category == entity.category && $0.value == entity.value }) {
            excludedEntities.remove(at: index)
        } else {
            excludedEntities.append(entity)
        }
        Task { await reanalyze() }
    }

    func addCustomTerm(value: String, category: EntityCategory) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !customTerms.contains(where: { $0.category == category && $0.value.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        customTerms.append(CustomEntityTerm(value: trimmed, category: category))
        Task { await reanalyze() }
    }

    func removeCustomTerm(_ term: CustomEntityTerm) {
        customTerms.removeAll { $0.id == term.id }
        Task { await reanalyze() }
    }

    private func reanalyze() async {
        guard !isBusy, !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        session = await Self.analyze(inputText, excluding: excludedEntities, additionalTerms: customTerms)
    }

    func copyLocally(_ text: String) {
        UIPasteboard.general.setItems(
            [[UTType.utf8PlainText.identifier: text]],
            options: [.localOnly: true]
        )
    }

    private nonisolated static func analyze(_ text: String, excluding: [DetectedEntity] = [], additionalTerms: [CustomEntityTerm] = []) async -> AnonymizationSession {
        AnonymizerEngine().anonymize(text, excluding: excluding, additionalTerms: additionalTerms)
    }

    private nonisolated static func readPDF(at url: URL) async throws -> (Data, AnonymizationSession) {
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
        return (data, AnonymizerEngine().anonymize(text))
    }

    private nonisolated static func redactPDF(_ data: Data, entities: [DetectedEntity]) async throws -> Data {
        guard let document = PDFDocument(data: data) else {
            throw PDFServiceError.documentNotReadable
        }
        let rects = try PDFService().redactionRects(for: entities.map(\.value), in: document)
        return try PDFRedactionExporter().redactedPDFData(from: document, redactionRects: rects)
    }
}
