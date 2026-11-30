import Foundation
import ImageIO
import UIKit
import Vision

enum OCRError: LocalizedError {
    case noImage
    case recognitionFailed(String)

    var errorDescription: String? {
        switch self {
        case .noImage:
            return "Kein Bild zur Texterkennung vorhanden."
        case .recognitionFailed(let message):
            return "OCR fehlgeschlagen: \(message)"
        }
    }
}

struct OCRTextResult {
    let text: String
    let observations: [VNRecognizedTextObservation]
}

final class OCRService {

    private let recognitionLanguages = ["de-DE", "en-US"]

    func recognizeText(in imageData: Data) async throws -> String {
        guard let image = UIImage(data: imageData) else {
            throw OCRError.noImage
        }
        return try await recognizeText(in: image)
    }

    func recognizeText(in image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else {
            throw OCRError.noImage
        }
        let handler = VNImageRequestHandler(cgImage: cgImage,
                                             orientation: image.imageOrientation.cgImageOrientation,
                                             options: [:])
        let result = try await recognize(with: handler)
        return result.text
    }

    func recognizeText(in cgImage: CGImage) async throws -> String {
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        let result = try await recognize(with: handler)
        return result.text
    }

    func recognize(in image: UIImage) async throws -> OCRTextResult {
        guard let cgImage = image.cgImage else {
            throw OCRError.noImage
        }
        let handler = VNImageRequestHandler(cgImage: cgImage,
                                             orientation: image.imageOrientation.cgImageOrientation,
                                             options: [:])
        return try await recognize(with: handler)
    }

    private func recognize(with handler: VNImageRequestHandler) async throws -> OCRTextResult {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = recognitionLanguages
        request.usesLanguageCorrection = true
        do {
            try handler.perform([request])
        } catch {
            throw OCRError.recognitionFailed(error.localizedDescription)
        }
        let observations = request.results ?? []
        let sorted = observations.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
        let lines = sorted.compactMap { $0.topCandidates(1).first?.string }
        return OCRTextResult(text: lines.joined(separator: "\n"), observations: sorted)
    }
}

private extension UIImage.Orientation {
    var cgImageOrientation: CGImagePropertyOrientation {
        switch self {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
