import Foundation
import PDFKit

enum PDFServiceError: LocalizedError {
    case documentNotReadable
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .documentNotReadable:
            return "PDF konnte nicht geladen werden."
        case .noTextFound:
            return "Kein extrahierbarer Text im PDF gefunden."
        }
    }
}

struct PDFPageText: Identifiable, Equatable {
    let id = UUID()
    let pageIndex: Int
    let text: String
}

final class PDFService {

    func loadDocument(at url: URL) throws -> PDFDocument {
        guard let document = PDFDocument(url: url), !document.isLocked, document.pageCount > 0 else {
            throw PDFServiceError.documentNotReadable
        }
        return document
    }

    func extractText(from url: URL) throws -> String {
        let document = try loadDocument(at: url)
        let text = extractText(from: document)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PDFServiceError.noTextFound
        }
        return text
    }

    func extractText(from document: PDFDocument) -> String {
        extractPageTexts(from: document).map(\.text).joined(separator: "\n\n")
    }

    func extractPageTexts(from document: PDFDocument) -> [PDFPageText] {
        (0..<document.pageCount).compactMap { index in
            guard let page = document.page(at: index), let text = page.string, !text.isEmpty else {
                return nil
            }
            return PDFPageText(pageIndex: index, text: text)
        }
    }

    func redactionRects(for values: [String], in document: PDFDocument) throws -> [Int: [CGRect]] {
        let searchableValues = Set(values.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        var missingValues = searchableValues
        var rects: [Int: [CGRect]] = [:]
        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex), let pageText = page.string else {
                continue
            }
            let nsText = pageText as NSString
            for value in searchableValues {
                var searchRange = NSRange(location: 0, length: nsText.length)
                while searchRange.location <= nsText.length {
                    let found = nsText.range(of: value, options: .caseInsensitive, range: searchRange)
                    if found.location == NSNotFound {
                        break
                    }
                    guard let selection = page.selection(for: found) else {
                        throw PDFExportError.missingRedactionBounds
                    }
                    let lineBounds = selection.selectionsByLine().map { $0.bounds(for: page) }
                    guard !lineBounds.isEmpty, lineBounds.allSatisfy({
                        !$0.isEmpty && !$0.isInfinite && page.bounds(for: .mediaBox).intersects($0)
                    }) else {
                        throw PDFExportError.missingRedactionBounds
                    }
                    rects[pageIndex, default: []].append(contentsOf: lineBounds)
                    missingValues.remove(value)
                    let nextLocation = found.location + max(found.length, 1)
                    searchRange = NSRange(location: nextLocation, length: nsText.length - nextLocation)
                }
            }
        }
        guard missingValues.isEmpty else {
            throw PDFExportError.missingRedactionBounds
        }
        return rects
    }
}
