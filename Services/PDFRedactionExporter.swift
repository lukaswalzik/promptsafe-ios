import CoreGraphics
import Foundation
import PDFKit
import UIKit

enum PDFExportError: LocalizedError {
    case emptyDocument
    case contextCreationFailed
    case missingRedactionBounds
    case renderFailed
    case invalidOutput

    var errorDescription: String? {
        switch self {
        case .emptyDocument:
            return "Das PDF enthält keine Seiten."
        case .contextCreationFailed:
            return "PDF-Ausgabekontext konnte nicht erstellt werden."
        case .missingRedactionBounds:
            return "Mindestens eine erkannte Stelle konnte im PDF nicht sicher geschwärzt werden."
        case .renderFailed:
            return "Die PDF-Seite konnte nicht gerendert werden."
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
        let data = try redactedPDFData(from: document, redactionRects: redactionRects, rasterScale: rasterScale)
        try data.write(to: destination, options: .atomic)
        return destination
    }

    func redactedPDFData(from document: PDFDocument,
                         redactionRects: [Int: [CGRect]],
                         rasterScale: CGFloat = 3.0) throws -> Data {
        guard document.pageCount > 0 else {
            throw PDFExportError.emptyDocument
        }
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            throw PDFExportError.contextCreationFailed
        }

        do {
            defer { context.closePDF() }
            for pageIndex in 0..<document.pageCount {
                guard let page = document.page(at: pageIndex), let pageRef = page.pageRef else {
                    throw PDFExportError.renderFailed
                }
                let mediaBox = pageRef.getBoxRect(.mediaBox)
                let rotated = pageRef.rotationAngle % 180 != 0
                let size = rotated ? CGSize(width: mediaBox.height, height: mediaBox.width) : mediaBox.size
                guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else {
                    throw PDFExportError.renderFailed
                }
                var outputBox = CGRect(origin: .zero, size: size)
                let transform = pageRef.getDrawingTransform(.mediaBox, rect: outputBox, rotate: 0,
                                                            preserveAspectRatio: true)
                let boxData = NSData(bytes: &outputBox, length: MemoryLayout<CGRect>.size)
                let rects = redactionRects[pageIndex] ?? []
                context.beginPDFPage([kCGPDFContextMediaBox: boxData] as CFDictionary)
                if rects.isEmpty {
                    context.saveGState()
                    context.concatenate(transform)
                    context.drawPDFPage(pageRef)
                    context.restoreGState()
                } else {
                    // Bake the black rectangles into the pixels. Never fall back to the original page.
                    guard let image = renderPage(pageRef, redactionRects: rects, outputBox: outputBox,
                                                 transform: transform, scale: rasterScale) else {
                        context.endPDFPage()
                        throw PDFExportError.renderFailed
                    }
                    context.draw(image, in: outputBox)
                }
                context.endPDFPage()
            }
        }

        // CGPDFContext writes its trailer when closed. Copy the bytes after that point.
        let output = data as Data
        guard PDFDocument(data: output)?.pageCount == document.pageCount else {
            throw PDFExportError.invalidOutput
        }
        return output
    }

    private func renderPage(_ page: CGPDFPage,
                            redactionRects: [CGRect],
                            outputBox: CGRect,
                            transform: CGAffineTransform,
                            scale: CGFloat) -> CGImage? {
        guard scale.isFinite, scale > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: outputBox.size, format: format)
        let image = renderer.image { rendererContext in
            UIColor.white.setFill()
            rendererContext.fill(outputBox)

            let context = rendererContext.cgContext
            context.translateBy(x: 0, y: outputBox.height)
            context.scaleBy(x: 1, y: -1)
            context.concatenate(transform)
            context.saveGState()
            context.drawPDFPage(page)
            context.restoreGState()
            context.setFillColor(UIColor.black.cgColor)
            for rect in redactionRects {
                context.fill(rect.insetBy(dx: -1.5, dy: -1.0))
            }
        }
        return image.cgImage
    }
}
