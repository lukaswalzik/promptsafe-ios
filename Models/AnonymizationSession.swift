import Foundation

struct AnonymizationSession: Identifiable, Equatable {
    let id: UUID
    let createdAt: Date
    var originalText: String
    var anonymizedText: String
    var entities: [DetectedEntity]

    init(originalText: String, anonymizedText: String, entities: [DetectedEntity], createdAt: Date = Date()) {
        self.id = UUID()
        self.createdAt = createdAt
        self.originalText = originalText
        self.anonymizedText = anonymizedText
        self.entities = entities
    }
}
