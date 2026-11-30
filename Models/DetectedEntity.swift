import Foundation

struct DetectedEntity: Identifiable, Equatable, Hashable {
    let id: UUID
    let category: EntityCategory
    let value: String
    let placeholder: String
    let range: Range<String.Index>

    init(category: EntityCategory, value: String, placeholder: String, range: Range<String.Index>) {
        self.id = UUID()
        self.category = category
        self.value = value
        self.placeholder = placeholder
        self.range = range
    }
}
