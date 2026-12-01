import SwiftUI
import UIKit

enum PlaceholderStyling {
    static func highlightedText(_ text: String, entities: [DetectedEntity]) -> AttributedString {
        let mutable = NSMutableAttributedString(string: text)
        let nsText = text as NSString
        for entity in entities {
            var searchRange = NSRange(location: 0, length: nsText.length)
            while searchRange.location <= nsText.length {
                let found = nsText.range(of: entity.placeholder, options: .literal, range: searchRange)
                if found.location == NSNotFound { break }
                let color = UIColor(chipColor(entity.category))
                mutable.addAttributes([
                    .foregroundColor: color,
                    .backgroundColor: color.withAlphaComponent(0.18),
                    .font: UIFont.monospacedSystemFont(ofSize: 15, weight: .semibold)
                ], range: found)
                let next = found.location + max(found.length, 1)
                searchRange = NSRange(location: next, length: nsText.length - next)
            }
        }
        return AttributedString(mutable)
    }

    static func chipColor(_ category: EntityCategory) -> Color {
        switch category {
        case .person: return .blue
        case .iban: return .orange
        case .email: return .teal
        case .phone: return .green
        case .postalCode: return .purple
        case .date: return .pink
        case .fileNumber: return .indigo
        }
    }
}

struct PlaceholderChipsView: View {
    let entities: [DetectedEntity]

    var body: some View {
        let placeholders = entities.reduce(into: [String: EntityCategory]()) { result, entity in
            result[entity.placeholder] = entity.category
        }
        return ScrollView(.horizontal) {
            HStack {
                ForEach(placeholders.keys.sorted(), id: \.self) { placeholder in
                    if let category = placeholders[placeholder] {
                        Text(verbatim: placeholder)
                            .font(.caption.monospaced())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(PlaceholderStyling.chipColor(category).opacity(0.22), in: Capsule())
                            .accessibilityLabel("\(category.displayName), \(placeholder)")
                    }
                }
            }
        }
        .accessibilityLabel("Erkannte Platzhalter")
    }
}
