import Foundation
import NaturalLanguage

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
        ##/\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7} ?[A-Z0-9]{0,4}\b/##

    private static let fileLabelPattern: Regex<Substring> =
        ##/\b(?:[Aa][Zz]\.?|[Aa]ktenzeichen|[Gg]eschäftszeichen|[Gg][Zz]\.?|[Ss]t\.?\s?[Nn][Rr]\.?|[Ss]teuer-?[Ii][Dd]\.?|[Ss]teuer-?[Ii]d\.?\s?[Nn][Rr]\.?|[Ss]teuer-?[Nn][Rr]\.?)\s?:?\s?[A-Za-z0-9](?:[A-Za-z0-9./-]{0,10}\d[A-Za-z0-9./-]{0,6})\b/##

    private static let datePattern: Regex<Substring> =
        ##/\b(?:\d{1,2}[./-]\d{1,2}[./-]\d{2,4}|\d{4}-\d{2}-\d{2}|\d{1,2}\.\s?(?:Januar|Februar|März|April|Mai|Juni|Juli|August|September|Oktober|November|Dezember)\s?\d{4})\b/##

    private static let phonePattern: Regex<Substring> =
        ##/(?:\b0|\b0049|\B\+49)(?:[\s./()-]?\d){7,12}\b/##

    private static let taxIdPattern: Regex<Substring> =
        ##/\b\d{11}\b/##

    private static let postalCodePattern: Regex<Substring> =
        ##/\b\d{5}\b/##

    func anonymize(_ text: String) -> AnonymizationSession {
        anonymize(text, excluding: [], additionalTerms: [])
    }

    func anonymize(_ text: String, excluding excludedEntities: [DetectedEntity], additionalTerms: [CustomEntityTerm]) -> AnonymizationSession {
        var matches = detect(in: text)

        var customPriority = matches.count
        for term in additionalTerms {
            let value = term.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            var searchStart = text.startIndex
            while searchStart < text.endIndex,
                  let range = text.range(of: value, options: .caseInsensitive, range: searchStart..<text.endIndex) {
                matches.append(RawMatch(category: term.category, priority: customPriority, range: range, value: String(text[range])))
                customPriority += 1
                searchStart = range.upperBound
            }
        }

        matches = resolveOverlaps(matches).filter { match in
            !excludedEntities.contains { $0.category == match.category && $0.value == match.value }
        }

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
        var result = text
        for entity in session.entities.sorted(by: { $0.placeholder.count > $1.placeholder.count }) {
            result = result.replacingOccurrences(of: entity.placeholder, with: entity.value)
        }
        return result
    }

    private func detect(in text: String) -> [RawMatch] {
        var matches: [RawMatch] = []

        func add(_ category: EntityCategory, _ pattern: Regex<Substring>) {
            for match in text.matches(of: pattern) {
                matches.append(RawMatch(category: category, priority: matches.count, range: match.range, value: String(match.output)))
            }
        }

        add(.email, Self.emailPattern)
        add(.iban, Self.ibanPattern)
        add(.fileNumber, Self.fileLabelPattern)
        add(.date, Self.datePattern)
        add(.phone, Self.phonePattern)
        add(.fileNumber, Self.taxIdPattern)
        add(.postalCode, Self.postalCodePattern)
        matches.append(contentsOf: nameMatches(in: text, basePriority: matches.count))

        return resolveOverlaps(matches)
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
            if let last = merged.last, text[last.upperBound..<range.lowerBound].allSatisfy(\.isWhitespace) {
                merged[merged.count - 1] = last.lowerBound..<range.upperBound
            } else {
                merged.append(range)
            }
        }

        return merged.enumerated().map { index, range in
            RawMatch(category: .person, priority: basePriority + index, range: range, value: String(text[range]))
        }
    }

    private static func normalizedKey(for category: EntityCategory, value: String) -> String {
        switch category {
        case .iban:
            return value.uppercased().replacingOccurrences(of: " ", with: "")
        case .email:
            return value.lowercased()
        case .phone:
            let digits = value.filter { $0.isNumber || $0 == "+" }
            if digits.hasPrefix("0049") {
                return "+49" + String(digits.dropFirst(4))
            }
            if digits.hasPrefix("0") {
                return "+49" + String(digits.dropFirst())
            }
            return digits
        default:
            return value.trimmingCharacters(in: .whitespaces)
        }
    }
}
