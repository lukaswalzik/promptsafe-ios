# Projektplan: PromptSafe (iOS)

## Meilenstein 1: Grundgerüst & AnonymizerEngine [Agent: Mistral Large 4]
- [x] Ordnerstruktur anlegen (`App/`, `Models/`, `Services/`, `ViewModels/`, `Views/`)
- [x] Datenmodelle erstellen (`AnonymizationSession`, `DetectedEntity`, `EntityCategory`)
- [x] `AnonymizerEngine.swift` implementieren: Erkennung deutscher sensibler Daten (Namen via `NLTagger`, IBAN, PLZ, Datum, E-Mail, Telefon, Akten-/Steuernummern via Regex)
- [x] Konsistente Platzhalter-Ersetzung (`[PERSON_1]`, `[IBAN_1]` etc.) inklusive Rückübersetzungs-Logik (`rehydrate`)

## Meilenstein 2: OCR- & PDF-Services [Agent: Mistral Large 4]
- [x] `OCRService.swift` mit Apple `Vision` (`de-DE`, `en-US`, `.accurate`) für Screenshots/Fotos bauen
- [x] `PDFService.swift` zum Auslesen von Text aus PDFs über `PDFKit` bauen
- [x] `PDFRedactionExporter.swift` für dauerhaft geschwärzte PDF-Exporte implementieren (Achtung: PDF-Koordinatensystem unten links beachten)

## Meilenstein 3: Logik-Review & SwiftUI-Oberfläche [Agent: OpenAI Codex]
- [x] Bestehende Services auf iOS-16.0+-Kompatibilität und Bugfreiheit prüfen (ohne Architektur-Umbau)
- [x] `AnonymizerViewModel.swift` als Verbindung zwischen Services und UI bauen
- [x] `MainAnonymizerView.swift` (Texteingabe, `PhotosPicker`, `.fileImporter`, farbige Platzhalter-Chips, Ein-Tap-Kopieren, PDF-Export)
- [x] `RehydrateView.swift` für die Rückübersetzung von KI-Antworten inkl. Klartext-Kopieren

## Meilenstein 4: Feinschliff & manuelle Kontrolle [Agent: Mistral Large 4 / OpenAI Codex]
- [x] `EntityReviewSheet.swift`: Einzelne erkannte Begriffe per Tap freigeben oder eigene Wörter manuell zur Schwärzungsliste hinzufügen
- [x] Abschlussprüfung gegen `AGENTS.md` und Test mit deutschen Beispieldokumenten (Arztbrief & Mietvertrag)
