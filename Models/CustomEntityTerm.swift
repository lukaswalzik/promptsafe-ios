import Foundation

struct CustomEntityTerm: Identifiable, Equatable, Hashable {
    let id: UUID
    let value: String
    let category: EntityCategory

    init(value: String, category: EntityCategory) {
        self.id = UUID()
        self.value = value
        self.category = category
    }
}
