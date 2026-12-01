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
        let result = try await recognize(in: image)
        return result.text
    }

    func recognizeText(in cgImage: CGImage) async throws -> String {
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        let result = try await recognize(with: handler)
        return result.text
    }

    func recognize(in image: UIImage) async throws -> OCRTextResult {
        let orientation = image.imageOrientation.cgImageOrientation
        let handler: VNImageRequestHandler
        if let cgImage = image.cgImage {
            handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        } else if let ciImage = image.ciImage {
            handler = VNImageRequestHandler(ciImage: ciImage, orientation: orientation, options: [:])
        } else {
            throw OCRError.noImage
        }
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
        let lines = Self.groupIntoReadingOrder(observations)
        let sortedObservations = lines.flatMap { $0 }
        let text = lines
            .map { line in
                line.compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
            }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        return OCRTextResult(text: text, observations: sortedObservations)
    }

    private static func groupIntoReadingOrder(_ observations: [VNRecognizedTextObservation]) -> [[VNRecognizedTextObservation]] {
        let topToBottom = observations.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
        var lines: [[VNRecognizedTextObservation]] = []

        for observation in topToBottom {
            let box = observation.boundingBox
            if let lastIndex = lines.indices.last,
               let anchor = lines[lastIndex].first?.boundingBox {
                let tolerance = max(box.height, anchor.height) * 0.55
                if abs(box.midY - anchor.midY) <= tolerance {
                    lines[lastIndex].append(observation)
                    continue
                }
            }
            lines.append([observation])
        }

        return lines.map { line in
            line.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
        }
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
