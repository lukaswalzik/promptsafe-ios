import CoreGraphics
import Foundation
import PDFKit
import UIKit

enum PDFExportError: LocalizedError {
    case emptyDocument
    case contextCreationFailed
    case renderFailed
    case invalidOutput

    var errorDescription: String? {
        switch self {
        case .emptyDocument:
            return "Das PDF enthält keine Seiten."
        case .contextCreationFailed:
            return "PDF-Ausgabekontext konnte nicht erstellt werden."
        case .renderFailed:
            return "Geschwärzte Seite konnte nicht gerendert werden."
        case .invalidOutput:
            return "Das geschwärzte PDF konnte nicht erzeugt werden."
        }
    }
}

final class PDFRedactionExporter {

    @discardableResult
    func exportRedactedPDF(from document: PDFDocument,
                            redactionRects: [Int: [CGRect]],
                            to destination: URL,
                            rasterScale: CGFloat = 3.0) throws -> URL {
        guard document.pageCount > 0 else {
            throw PDFExportError.emptyDocument
        }
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: nil, auxiliaryInfo: nil) else {
            throw PDFExportError.contextCreationFailed
        }

        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else {
                continue
            }
            let mediaBox = page.bounds(for: .mediaBox)
            var box = mediaBox
            let boxData = NSData(bytes: &box, length: MemoryLayout<CGRect>.size)
            context.beginPDFPage([kCGPDFContextMediaBox: boxData] as CFDictionary)

            let rects = redactionRects[pageIndex] ?? []
            if rects.isEmpty, let pageRef = page.pageRef {
                context.drawPDFPage(pageRef)
            } else if let image = renderPage(page, redactionRects: rects, mediaBox: mediaBox, scale: rasterScale) {
                context.draw(image, in: mediaBox)
            } else if let pageRef = page.pageRef {
                context.drawPDFPage(pageRef)
            } else {
                throw PDFExportError.renderFailed
            }
            context.endPDFPage()
        }
        context.closePDF()

        guard let output = PDFDocument(data: data as Data), output.pageCount > 0 else {
            throw PDFExportError.invalidOutput
        }
        try output.write(to: destination)
        return destination
    }

    private func renderPage(_ page: PDFPage,
                            redactionRects: [CGRect],
                            mediaBox: CGRect,
                            scale: CGFloat) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        let renderer = UIGraphicsImageRenderer(size: mediaBox.size, format: format)
        let image = renderer.image { rendererContext in
            UIColor.white.setFill()
            rendererContext.fill(CGRect(origin: .zero, size: mediaBox.size))

            let cgContext = rendererContext.cgContext
            cgContext.saveGState()
            cgContext.translateBy(x: 0, y: mediaBox.height)
            cgContext.scaleBy(x: 1, y: -1)
            cgContext.translateBy(x: -mediaBox.minX, y: -mediaBox.minY)
            page.draw(with: .mediaBox, to: cgContext)
            cgContext.restoreGState()

            cgContext.setFillColor(UIColor.black.cgColor)
            for rect in redactionRects {
                let local = CGRect(x: rect.minX - mediaBox.minX,
                                   y: rect.minY - mediaBox.minY,
                                   width: rect.width,
                                   height: rect.height)
                let flipped = CGRect(x: local.minX,
                                     y: mediaBox.height - local.maxY,
                                     width: local.width,
                                     height: local.height)
                cgContext.fill(flipped)
            }
        }
        return image.cgImage
    }
}
