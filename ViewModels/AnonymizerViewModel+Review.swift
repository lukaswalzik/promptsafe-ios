import Foundation

extension AnonymizerViewModel {
    var reviewableEntities: [ReviewableEntity] {
        var seenOrder: [String] = []
        var grouped: [String: (entity: DetectedEntity, count: Int)] = [:]
        for entity in baselineEntities {
            let key = Self.entityKey(for: entity)
            if var existing = grouped[key] {
                existing.count += 1
                grouped[key] = existing
            } else {
                seenOrder.append(key)
                grouped[key] = (entity, 1)
            }
        }

        let activeByKey: [String: String] = (session?.entities ?? []).reduce(into: [:]) { dict, entity in
            let key = Self.entityKey(for: entity)
            if dict[key] == nil {
                dict[key] = entity.placeholder
            }
        }

        return seenOrder.compactMap { key in
            guard let item = grouped[key] else { return nil }
            let excluded = isEntityExcluded(item.entity)
            return ReviewableEntity(
                id: key,
                entity: item.entity,
                occurrenceCount: item.count,
                isRedacted: !excluded,
                activePlaceholder: excluded ? nil : activeByKey[key]
            )
        }
    }

    func customTermMatchCount(_ term: CustomEntityTerm) -> Int {
        guard let entities = session?.entities else { return 0 }
        let target = term.value.trimmingCharacters(in: .whitespacesAndNewlines)
        return entities.filter {
            $0.category == term.category && $0.value.caseInsensitiveCompare(target) == .orderedSame
        }.count
    }

    func isEntityExcluded(_ entity: DetectedEntity) -> Bool {
        let targetKey = Self.entityKey(for: entity)
        return excludedEntities.contains { Self.entityKey(for: $0) == targetKey }
    }

    func toggleEntityRedaction(_ entity: DetectedEntity) {
        let targetKey = Self.entityKey(for: entity)
        if let index = excludedEntities.firstIndex(where: { Self.entityKey(for: $0) == targetKey }) {
            excludedEntities.remove(at: index)
        } else {
            excludedEntities.append(entity)
        }
        scheduleReanalyze()
    }

    func addCustomTerm(value: String, category: EntityCategory) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !customTerms.contains(where: { $0.category == category && $0.value.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            return
        }
        customTerms.append(CustomEntityTerm(value: trimmed, category: category))
        scheduleReanalyze()
    }

    func removeCustomTerm(_ term: CustomEntityTerm) {
        customTerms.removeAll { $0.id == term.id }
        scheduleReanalyze()
    }

    static func entityKey(for entity: DetectedEntity) -> String {
        "\(entity.category.rawValue)|\(AnonymizerEngine.normalizedKey(for: entity.category, value: entity.value))"
    }
}
