import Foundation
import NaturalLanguage

struct RehydrationResult: Equatable {
    let text: String
    let replacedCount: Int
}

final class AnonymizerEngine {

    private struct RawMatch {
        let category: EntityCategory
        let priority: Int
        let range: Range<String.Index>
        let value: String
    }

    private static let emailPattern: Regex<Substring> =
        ##/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b/##

    private static let ibanPattern: Regex<Substring> =
        ##/\b[A-Z]{2}\d{2}(?:[ \t\u{00A0}]?[A-Z0-9]{4}){2,7}(?:[ \t\u{00A0}]?[A-Z0-9]{1,4})?\b/##

    private static let fileLabelPattern: Regex<Substring> =
        ##/\b(?:[Aa][Zz]\.?|[Aa]ktenzeichen|[Gg]eschäftszeichen|[Gg][Zz]\.?|[Ss]t\.?[ \t-]?[Nn][Rr]\.?|[Ss]teuer-?[Ii][Dd]\.?|[Ss]teuer-?[Ii]d\.?[ \t]?[Nn][Rr]\.?|[Ss]teuer-?[Nn][Rr]\.?)[ \t]?:?[ \t]?[A-Za-z0-9](?:[A-Za-z0-9./-]{0,12}\d[A-Za-z0-9./-]{0,6})\b/##

    private static let datePattern: Regex<Substring> =
        ##/\b(?:\d{1,2}[./-]\d{1,2}[./-]\d{2,4}|\d{4}-\d{2}-\d{2}|\d{1,2}\.[ \t]?(?:Januar|Februar|März|April|Mai|Juni|Juli|August|September|Oktober|November|Dezember)[ \t]?\d{4})\b/##

    private static let phonePattern: Regex<Substring> =
        ##/(?:(?:\+49|\b0049)[ \t./-]{0,2}(?:\(0\)[ \t./-]{0,2})?(?:[ \t./()-]{0,3}\d){6,12}|\(0\d{2,5}\)[ \t./-]{0,2}(?:[ \t./-]{0,3}\d){5,12}|\b0(?:[ \t./()-]{0,3}\d){7,12})\b/##

    private static let taxIdPattern: Regex<Substring> =
        ##/\b\d{11}\b/##

    private static let postalCodePattern: Regex<Substring> =
        ##/\b\d{5}\b/##

    private static let placeholderPattern: Regex<Substring> =
        ##/\[[A-Za-z]+_\d+\]/##

    func anonymize(_ text: String) -> AnonymizationSession {
        anonymize(text, excluding: [], additionalTerms: [])
    }

    func anonymize(_ text: String, excluding excludedEntities: [DetectedEntity], additionalTerms: [CustomEntityTerm]) -> AnonymizationSession {
        var customMatches: [RawMatch] = []
        let sortedTerms = additionalTerms.sorted { $0.value.count > $1.value.count }
        for term in sortedTerms {
            let value = term.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            var searchStart = text.startIndex
            while searchStart < text.endIndex,
                  let range = text.range(of: value, options: .caseInsensitive, range: searchStart..<text.endIndex) {
                customMatches.append(
                    RawMatch(category: term.category, priority: customMatches.count, range: range, value: String(text[range]))
                )
                searchStart = range.upperBound
            }
        }

        let excludedKeys = Set(excludedEntities.map {
            ExclusionKey(category: $0.category, normalized: Self.normalizedKey(for: $0.category, value: $0.value))
        })

        let autoMatches = detect(in: text, basePriority: customMatches.count).filter { match in
            let key = ExclusionKey(category: match.category, normalized: Self.normalizedKey(for: match.category, value: match.value))
            return !excludedKeys.contains(key)
        }

        let matches = resolveOverlaps(customMatches + autoMatches)

        var counters: [EntityCategory: Int] = [:]
        var placeholders: [EntityCategory: [String: String]] = [:]

        let entities: [DetectedEntity] = matches.map { match in
            let key = Self.normalizedKey(for: match.category, value: match.value)
            let placeholder: String
            if let existing = placeholders[match.category]?[key] {
                placeholder = existing
            } else {
                var candidate: String
                repeat {
                    counters[match.category, default: 0] += 1
                    candidate = "[\(match.category.placeholderPrefix)_\(counters[match.category, default: 0])]"
                } while text.contains(candidate)
                placeholder = candidate
                placeholders[match.category, default: [:]][key] = placeholder
            }
            return DetectedEntity(category: match.category, value: match.value, placeholder: placeholder, range: match.range)
        }

        var anonymized = text
        for entity in entities.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
            anonymized.replaceSubrange(entity.range, with: entity.placeholder)
        }

        return AnonymizationSession(originalText: text, anonymizedText: anonymized, entities: entities)
    }

    func rehydrate(_ text: String, in session: AnonymizationSession) -> String {
        rehydrateWithCount(text, in: session).text
    }

    func rehydrateWithCount(_ text: String, in session: AnonymizationSession) -> RehydrationResult {
        var lookup: [String: String] = [:]
        for entity in session.entities {
            let key = entity.placeholder.uppercased()
            if lookup[key] == nil {
                lookup[key] = entity.value
            }
        }
        guard !lookup.isEmpty else {
            return RehydrationResult(text: text, replacedCount: 0)
        }

        var result = ""
        var cursor = text.startIndex
        var replacedCount = 0

        for match in text.matches(of: Self.placeholderPattern) {
            let token = String(match.output)
            if let originalValue = lookup[token.uppercased()] {
                result.append(contentsOf: text[cursor..<match.range.lowerBound])
                result.append(originalValue)
                cursor = match.range.upperBound
                replacedCount += 1
            }
        }

        result.append(contentsOf: text[cursor..<text.endIndex])
        return RehydrationResult(text: result, replacedCount: replacedCount)
    }

    private func detect(in text: String, basePriority: Int) -> [RawMatch] {
        var matches: [RawMatch] = []

        func nextPriority() -> Int {
            basePriority + matches.count
        }

        func add(_ category: EntityCategory, _ pattern: Regex<Substring>) {
            for match in text.matches(of: pattern) {
                matches.append(RawMatch(category: category, priority: nextPriority(), range: match.range, value: String(match.output)))
            }
        }

        add(.email, Self.emailPattern)
        matches.append(contentsOf: ibanMatches(in: text, basePriority: nextPriority()))
        add(.fileNumber, Self.fileLabelPattern)
        add(.date, Self.datePattern)
        add(.phone, Self.phonePattern)
        add(.fileNumber, Self.taxIdPattern)
        add(.postalCode, Self.postalCodePattern)
        matches.append(contentsOf: nameMatches(in: text, basePriority: nextPriority()))

        return resolveOverlaps(matches)
    }

    private func ibanMatches(in text: String, basePriority: Int) -> [RawMatch] {
        var results: [RawMatch] = []
        for match in text.matches(of: Self.ibanPattern) {
            var range = match.range
            if let wsIndex = text[range].lastIndex(where: { $0 == " " || $0 == "\t" || $0 == "\u{00A0}" }) {
                let tailStart = text.index(after: wsIndex)
                let tail = text[tailStart..<range.upperBound]
                let prefixCompactCount = text[range.lowerBound..<wsIndex].filter { $0.isLetter || $0.isNumber }.count
                if !tail.isEmpty, tail.allSatisfy(\.isLetter), prefixCompactCount >= 15 {
                    range = range.lowerBound..<wsIndex
                }
            }
            let value = String(text[range])
            let compactLength = value.filter { $0.isLetter || $0.isNumber }.count
            guard (15...34).contains(compactLength) else { continue }
            results.append(RawMatch(category: .iban, priority: basePriority + results.count, range: range, value: value))
        }
        return results
    }

    private func resolveOverlaps(_ matches: [RawMatch]) -> [RawMatch] {
        let byPriority = matches.sorted { $0.priority < $1.priority }
        var kept: [RawMatch] = []
        for match in byPriority where kept.allSatisfy({ !$0.range.overlaps(match.range) }) {
            kept.append(match)
        }
        return kept.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    private func nameMatches(in text: String, basePriority: Int) -> [RawMatch] {
        guard !text.isEmpty else { return [] }
        let tagger = NLTagger(tagSchemes: [.nameType])
        let range = text.startIndex..<text.endIndex
        tagger.string = text
        tagger.setLanguage(.german, range: range)

        var wordRanges: [Range<String.Index>] = []
        tagger.enumerateTags(in: range, unit: .word, scheme: .nameType) { tag, range in
            if tag == .personalName {
                wordRanges.append(range)
            }
            return true
        }

        var merged: [Range<String.Index>] = []
        for range in wordRanges {
            if let last = merged.last,
               text[last.upperBound..<range.lowerBound].allSatisfy({ $0.isWhitespace && !$0.isNewline }) {
                merged[merged.count - 1] = last.lowerBound..<range.upperBound
            } else {
                merged.append(range)
            }
        }

        return merged.enumerated().map { index, range in
            RawMatch(category: .person, priority: basePriority + index, range: range, value: String(text[range]))
        }
    }

    static func normalizedKey(for category: EntityCategory, value: String) -> String {
        switch category {
        case .iban:
            return value.uppercased().filter { $0.isLetter || $0.isNumber }
        case .email:
            return value.lowercased()
        case .phone:
            let digits = value.filter { $0.isNumber || $0 == "+" }
            if digits.hasPrefix("+490") {
                return "+49" + String(digits.dropFirst(4))
            }
            if digits.hasPrefix("00490") {
                return "+49" + String(digits.dropFirst(5))
            }
            if digits.hasPrefix("0049") {
                return "+49" + String(digits.dropFirst(4))
            }
            if digits.hasPrefix("0") {
                return "+49" + String(digits.dropFirst())
            }
            return digits
        case .person:
            return value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        default:
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private struct ExclusionKey: Hashable {
        let category: EntityCategory
        let normalized: String
    }
}
