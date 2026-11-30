import Foundation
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
                                             orientation: CGImagePropertyOrientation(image.imageOrientation),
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
                                             orientation: CGImagePropertyOrientation(image.imageOrientation),
                                             options: [:])
        return try await recognize(with: handler)
    }

    private func recognize(with handler: VNImageRequestHandler) async throws -> OCRTextResult {
        let observations: [VNRecognizedTextObservation] = try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: OCRError.recognitionFailed(error.localizedDescription))
                    return
                }
                let results = (request.results as? [VNRecognizedTextObservation]) ?? []
                continuation.resume(returning: results)
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = recognitionLanguages
            request.usesLanguageCorrection = true
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: OCRError.recognitionFailed(error.localizedDescription))
            }
        }
        let sorted = observations.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
        let lines = sorted.compactMap { $0.topCandidates(1).first?.string }
        return OCRTextResult(text: lines.joined(separator: "\n"), observations: sorted)
    }
}
