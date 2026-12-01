import Foundation

enum InputSource: Equatable {
    case screenshot
    case pdf(name: String, pageCount: Int)

    var label: String {
        switch self {
        case .screenshot:
            return "Screenshot (OCR)"
        case .pdf(let name, let pageCount):
            let pages = pageCount == 1 ? "1 Seite" : "\(pageCount) Seiten"
            return "\(name) · \(pages)"
        }
    }

    var iconName: String {
        switch self {
        case .screenshot: return "photo"
        case .pdf: return "doc.richtext"
        }
    }
}

struct ReviewableEntity: Identifiable, Equatable {
    let id: String
    let entity: DetectedEntity
    let occurrenceCount: Int
    let isRedacted: Bool
    let activePlaceholder: String?
}
