import SwiftUI

enum PlaceholderStyling {
    static func highlightedText(_ text: String, entities: [DetectedEntity]) -> AttributedString {
        var attributed = AttributedString(text)
        attributed.font = .callout

        var seen: [String: EntityCategory] = [:]
        for entity in entities where seen[entity.placeholder] == nil {
            seen[entity.placeholder] = entity.category
        }

        for (placeholder, category) in seen {
            let color = chipColor(category)
            var searchStart = attributed.startIndex
            while searchStart < attributed.endIndex,
                  let range = attributed[searchStart..<attributed.endIndex].range(of: placeholder, options: .literal) {
                attributed[range].foregroundColor = color
                attributed[range].backgroundColor = color.opacity(0.16)
                attributed[range].font = .callout.monospaced().weight(.semibold)
                searchStart = range.upperBound
            }
        }
        return attributed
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
    var onTap: (() -> Void)? = nil

    private var uniquePlaceholders: [(placeholder: String, category: EntityCategory, count: Int)] {
        var order: [String] = []
        var map: [String: (category: EntityCategory, count: Int)] = [:]
        for entity in entities {
            if var existing = map[entity.placeholder] {
                existing.count += 1
                map[entity.placeholder] = existing
            } else {
                order.append(entity.placeholder)
                map[entity.placeholder] = (entity.category, 1)
            }
        }
        return order.compactMap { placeholder in
            guard let item = map[placeholder] else { return nil }
            return (placeholder, item.category, item.count)
        }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(uniquePlaceholders, id: \.placeholder) { item in
                    let color = PlaceholderStyling.chipColor(item.category)
                    chipContent(item: item, color: color)
                        .onTapGesture {
                            onTap?()
                        }
                }
            }
            .padding(.vertical, 2)
        }
        .accessibilityLabel("Erkannte Platzhalter")
    }

    private func chipContent(
        item: (placeholder: String, category: EntityCategory, count: Int),
        color: Color
    ) -> some View {
        HStack(spacing: 5) {
            Image(systemName: item.category.iconName)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(color)
            Text(verbatim: item.placeholder)
                .font(.caption.monospaced().weight(.medium))
                .foregroundStyle(.primary)
            if item.count > 1 {
                Text("×\(item.count)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.14), in: Capsule())
        .overlay(Capsule().stroke(color.opacity(0.28), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.category.displayName), \(item.placeholder), \(item.count) Mal")
    }
}
