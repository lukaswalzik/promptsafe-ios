import Foundation
import PDFKit

enum PDFServiceError: LocalizedError {
    case documentNotReadable
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .documentNotReadable:
            return "PDF konnte nicht geladen werden oder ist passwortgeschützt."
        case .noTextFound:
            return "Kein extrahierbarer Text im PDF gefunden (möglicherweise ein reiner Scan)."
        }
    }
}

struct PDFPageText: Identifiable, Equatable {
    var id: Int { pageIndex }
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
                while searchRange.location < nsText.length {
                    let found = nsText.range(of: value, options: .caseInsensitive, range: searchRange)
                    if found.location == NSNotFound {
                        break
                    }
                    guard let selection = page.selection(for: found) else {
                        throw PDFExportError.missingRedactionBounds
                    }
                    let lineBounds = validLineBounds(from: selection, on: page)
                    guard !lineBounds.isEmpty else {
                        throw PDFExportError.missingRedactionBounds
                    }
                    rects[pageIndex, default: []].append(contentsOf: lineBounds)
                    missingValues.remove(value)
                    let nextLocation = found.location + max(found.length, 1)
                    searchRange = NSRange(location: nextLocation, length: nsText.length - nextLocation)
                }
            }
        }

        // Fallback via PDFKit's document-wide search (handles ligatures & wrapped text)
        for value in Array(missingValues) {
            let selections = document.findString(value, withOptions: .caseInsensitive)
            var matched = false
            for selection in selections {
                for page in selection.pages {
                    let pageIndex = document.index(for: page)
                    guard pageIndex != NSNotFound else { continue }
                    let lineBounds = validLineBounds(from: selection, on: page)
                    if !lineBounds.isEmpty {
                        rects[pageIndex, default: []].append(contentsOf: lineBounds)
                        matched = true
                    }
                }
            }
            if matched {
                missingValues.remove(value)
            }
        }

        guard missingValues.isEmpty else {
            throw PDFExportError.missingRedactionBounds
        }
        return rects
    }

    private func validLineBounds(from selection: PDFSelection, on page: PDFPage) -> [CGRect] {
        let mediaBox = page.bounds(for: .mediaBox)
        return selection.selectionsByLine()
            .filter { $0.pages.contains(page) }
            .map { $0.bounds(for: page) }
            .filter { !$0.isEmpty && !$0.isInfinite && mediaBox.intersects($0) }
    }
}
