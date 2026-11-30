# Projektplan: PromptSafe (iOS)

## Meilenstein 1: Grundgerüst & AnonymizerEngine [Agent: Mistral Large 4]
- [ ] Ordnerstruktur anlegen (`App/`, `Models/`, `Services/`, `ViewModels/`, `Views/`)
- [ ] Datenmodelle erstellen (`AnonymizationSession`, `DetectedEntity`, `EntityCategory`)
- [ ] `AnonymizerEngine.swift` implementieren: Erkennung deutscher sensibler Daten (Namen via `NLTagger`, IBAN, PLZ, Datum, E-Mail, Telefon, Akten-/Steuernummern via Regex)
- [ ] Konsistente Platzhalter-Ersetzung (`[PERSON_1]`, `[IBAN_1]` etc.) inklusive Rückübersetzungs-Logik (`rehydrate`)

## Meilenstein 2: OCR- & PDF-Services [Agent: Mistral Large 4]
- [ ] `OCRService.swift` mit Apple `Vision` (`de-DE`, `en-US`, `.accurate`) für Screenshots/Fotos bauen
- [ ] `PDFService.swift` zum Auslesen von Text aus PDFs über `PDFKit` bauen
- [ ] `PDFRedactionExporter.swift` für dauerhaft geschwärzte PDF-Exporte implementieren (Achtung: PDF-Koordinatensystem unten links beachten)

## Meilenstein 3: Logik-Review & SwiftUI-Oberfläche [Agent: OpenAI Codex]
- [ ] Bestehende Services auf iOS-16.0+-Kompatibilität und Bugfreiheit prüfen (ohne Architektur-Umbau)
- [ ] `AnonymizerViewModel.swift` als Verbindung zwischen Services und UI bauen
- [ ] `MainAnonymizerView.swift` (Texteingabe, `PhotosPicker`, `.fileImporter`, farbige Platzhalter-Chips, Ein-Tap-Kopieren, PDF-Export)
- [ ] `RehydrateView.swift` für die Rückübersetzung von KI-Antworten inkl. Klartext-Kopieren

## Meilenstein 4: Feinschliff & manuelle Kontrolle [Agent: Mistral Large 4 / OpenAI Codex]
- [ ] `EntityReviewSheet.swift`: Einzelne erkannte Begriffe per Tap freigeben oder eigene Wörter manuell zur Schwärzungsliste hinzufügen
- [ ] Abschlussprüfung gegen `AGENTS.md` und Test mit deutschen Beispieldokumenten (Arztbrief & Mietvertrag)
