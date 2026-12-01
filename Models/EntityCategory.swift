import Foundation

enum EntityCategory: String, Codable, CaseIterable {
    case person
    case iban
    case email
    case phone
    case postalCode
    case date
    case fileNumber

    var placeholderPrefix: String {
        switch self {
        case .person: return "PERSON"
        case .iban: return "IBAN"
        case .email: return "EMAIL"
        case .phone: return "PHONE"
        case .postalCode: return "PLZ"
        case .date: return "DATE"
        case .fileNumber: return "FILE"
        }
    }

    var displayName: String {
        switch self {
        case .person: return "Person"
        case .iban: return "IBAN"
        case .email: return "E-Mail"
        case .phone: return "Telefonnummer"
        case .postalCode: return "PLZ"
        case .date: return "Datum"
        case .fileNumber: return "Akten-/Steuernummer"
        }
    }

    var iconName: String {
        switch self {
        case .person: return "person.fill"
        case .iban: return "creditcard.fill"
        case .email: return "envelope.fill"
        case .phone: return "phone.fill"
        case .postalCode: return "mappin.circle.fill"
        case .date: return "calendar"
        case .fileNumber: return "doc.text.fill"
        }
    }
}
