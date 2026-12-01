# 🛡️ PromptSafe (iOS)

[![iOS 16 Build Check](https://github.com/lukaswalzik/promptsafe-ios/actions/workflows/build.yml/badge.svg)](https://github.com/lukaswalzik/promptsafe-ios/actions/workflows/build.yml)
[![Release IPA](https://github.com/lukaswalzik/promptsafe-ios/actions/workflows/release-ipa.yml/badge.svg)](https://github.com/lukaswalzik/promptsafe-ios/actions/workflows/release-ipa.yml)

**100 % lokale Offline-iOS-App zur On-Device-Anonymisierung von Texten, Screenshots und PDFs vor der Nutzung in KI-Tools wie ChatGPT, Claude oder Gemini.**

Sensible Daten verlassen niemals dein iPhone: PromptSafe ersetzt erkannte Angaben konsistent durch Platzhalter (z. B. `[PERSON_1]`, `[IBAN_1]`), exportiert auf Wunsch dauerhaft geschwärzte PDFs und übersetzt die spätere KI-Antwort lokal wieder zurück in Klartext.

---

## ✨ Funktionen

- **Text-, Screenshot- & PDF-Import:** Direkt einfügen, aus der Zwischenablage übernehmen, Screenshots per Apple `Vision`-OCR (`de-DE`, `en-US`, `.accurate`) auslesen oder PDFs über den nativen `UIDocumentPicker` bzw. *„Öffnen in PromptSafe“* laden.
- **Konsistente Platzhalter & Rückübersetzung:** Gleiche Daten erhalten denselben Platzhalter (`[PERSON_1]`, `[IBAN_1]`, …). Die Antwort einer KI lässt sich in Schritt 2 mit einem Tippen wieder in Klartext umwandeln – inklusive Anzeige, wie viele Platzhalter ersetzt wurden.
- **Volle manuelle Kontrolle:** Im Review-Sheet (*„Anpassen“*) lassen sich einzelne erkannte Begriffe gezielt freigeben oder wieder aktivieren sowie eigene Begriffe (z. B. Firmenname, Straße oder Projektcode) zur Schwärzung ergänzen.
- **Dauerhafte PDF-Schwärzung:** Geschwärzte PDF-Seiten werden als Rasterbild mit eingebrannten schwarzen Balken neu erzeugt – unterliegender Text ist im exportierten PDF nicht mehr vorhanden oder kopierbar.
- **100 % Offline & ohne Drittanbieter-SDKs:** Keine Netzwerkverbindungen, keine Analytics, kein Tracking. Kopierte Texte landen ausschließlich in der lokalen Zwischenablage (`localOnly`, ohne iCloud-Universal-Clipboard-Sync).
- **Natives iOS-16-Design:** Modernes Karten-UI für Light & Dark Mode, Dynamic-Type-Highlighting, farbige Platzhalter-Chips und Haptik-Feedback.

---

## 🔄 Ablauf in 2 Schritten

1. **Schwärzen:** Text einfügen oder Screenshot/PDF importieren → sensible Stellen werden automatisch markiert und ersetzt → bei Bedarf unter *„Anpassen“* feinjustieren → anonymisierten Text kopieren (oder geschwärztes PDF teilen) und in dein KI-Tool einfügen.
2. **Rückübersetzen:** KI-Antwort mit Platzhaltern kopieren → unter *„2. Rückübersetzen“* einfügen → der wiederhergestellte Klartext erscheint sofort lokal und lässt sich mit einem Tippen kopieren.

---

## 🔍 Automatisch erkannte Daten

| Kategorie | Platzhalter | Erkennung | Beispiele |
| :--- | :--- | :--- | :--- |
| **Person** | `[PERSON_n]` | Apple `NaturalLanguage` (`NLTagger`, `de`) | `Max Mustermann`, `Erika Musterfrau` |
| **IBAN** | `[IBAN_n]` | Regex + Längenprüfung (15–34 Zeichen) | `DE89 3704 0044 0532 0130 00` |
| **E-Mail** | `[EMAIL_n]` | Regex | `max.mustermann@example.de` |
| **Telefonnummer** | `[PHONE_n]` | Regex (DE-Formate & Normalisierung) | `+49 (0) 30 1234567`, `(030) 12345678`, `030 / 9018-0` |
| **Postleitzahl** | `[PLZ_n]` | Regex (5-stellig) | `10115`, `01067` |
| **Datum** | `[DATE_n]` | Regex (DE & ISO) | `14.05.1982`, `3. März 2025`, `2025-03-03` |
| **Akten-/Steuernummer** | `[FILE_n]` | Regex (Az., Gz., St.-Nr., 11-stellige Steuer-ID) | `Az. 2024/12345-B`, `St.-Nr.: 12/345/67890` |
| **Eigene Begriffe** | nach Kategorie | Manuell im Review-Sheet (höchste Priorität) | Firmenname, Adresse, Kundennummer |

---

## 🏗️ Projektstruktur

```text
promptsafe-ios/
├── App/                    # App-Einstiegspunkt & Info.plist (PDF-Registrierung)
├── Models/                 # Datenmodelle (EntityCategory, Session, ReviewableEntity, …)
├── Services/               # Reine On-Device-Logik (AnonymizerEngine, OCR, PDF & Export)
├── ViewModels/             # State-Management (AnonymizerViewModel + Review-Extension)
├── Views/                  # SwiftUI-Oberfläche & wiederverwendbare Komponenten
│   └── Components/         # DesignSystem, AnonymizedResultCard, PDFDocumentPicker
├── .github/workflows/      # iOS 16 Build Check & Release IPA Workflow
├── project.yml             # XcodeGen-Konfiguration (iOS 16.0+, Swift 5.9+)
└── PLAN.md                 # Meilensteine & Fortschritt
```

---

## 📦 Build & Installation

### Voraussetzungen
- **iOS 16.0+**
- **Swift 5.9+** (ausschließlich native Apple-Frameworks: `SwiftUI`, `Vision`, `PDFKit`, `NaturalLanguage`, `PhotosUI`, `Foundation`)

### Option A: `.ipa` direkt über GitHub Actions bauen *(ohne Mac)*
1. Auf GitHub zu **Actions → [Release IPA](https://github.com/lukaswalzik/promptsafe-ios/actions/workflows/release-ipa.yml)** wechseln.
2. **Run workflow** auf Branch `main` starten (oder einen neuen `v*`-Tag pushen).
3. Nach erfolgreichem Durchlauf unter **Artifacts** die Datei `PromptSafe.ipa` herunterladen.
4. Die unsignierte `.ipa` mit einem Sideloading-Tool (z. B. AltStore, SideStore oder Sideloadly) signieren und auf dem iPhone installieren.

### Option B: Lokal in Xcode bauen *(mit Mac)*
```bash
brew install xcodegen
xcodegen generate
open PromptSafe.xcodeproj
```
Anschließend in Xcode das Zielgerät oder einen iOS-16+-Simulator wählen und mit `⌘R` starten.

---

## 📋 Weiterführende Infos

- Projekt-Meilensteine & Status: [`PLAN.md`](PLAN.md)
- Entwicklungsrichtlinien: [`AGENTS.md`](AGENTS.md)