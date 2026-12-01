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

## Meilenstein 5: PDF-Import-Fix & Tab-Navigation [Agent: Mistral Large 4]
- [x] PDF-Import gehärtet: `.fileImporter` explizit mit `[UTType.pdf]`, `url.startAccessingSecurityScopedResource()`/`defer stop…` um den gesamten PDF-Lesevorgang in `AnonymizerViewModel.readPDF`
- [x] `PromptSafeApp.swift`: TabView mit „Schwärzen“ (`shield.lefthalf.filled`) und „Rückübersetzen“ (`arrow.uturn.backward.circle`), gemeinsames `AnonymizerViewModel` via `environmentObject`
- [x] `MainAnonymizerView.swift`: Karten-Design (`systemGroupedBackground`, `secondarySystemGroupedBackground`, cornerRadius 14) mit Eingabe-Karte (TextEditor mit Rahmen & Platzhalter, Zwischenablage/Leeren, Screenshot/PDF-Import), „Jetzt anonymisieren“, „Begriffe prüfen“ und Ergebnis-Karte (hervorgehobene Platzhalter, Kopieren mit Haptik & „Kopiert!“, ShareLink fürs geschwärzte PDF)
- [x] `RehydrateView.swift` als Tab im selben Karten-Design: Einfügen-Button für die KI-Antwort, Klartext-Karte mit Ein-Tap-Kopieren

## Meilenstein 6: Nativer PDF-Picker & UI-Redesign [Agent: Mistral Large 4]
- [x] `Views/Components/PDFDocumentPicker.swift`: `UIDocumentPickerViewController(forOpeningContentTypes: [UTType.pdf], asCopy: true)` als `UIViewControllerRepresentable` – `didPickDocumentsAt` liefert eine lesbare lokale Kopie, die direkt an `AnonymizerViewModel.importPDF(at:)` geht; `CFBundleDocumentTypes` (public.pdf / com.adobe.pdf) in `App/Info.plist` ergänzt
- [x] UI-Redesign iOS 16: App-Header mit Icon-Badge (`shield.checkerboard`, Indigo-Verlauf), Titel „PromptSafe“ und grünem Pill „100 % Lokal & Offline“; Segmented Control „1. Schwärzen“ / „2. Rückübersetzen“ in `RootView`
- [x] Eingabe-Karte mit 1pt-Rahmen (`Color.primary.opacity(0.1)`), Monospace-TextEditor, „Aus Zwischenablage einfügen“-Chip, gleichwertigen „Screenshot“/„PDF wählen“-Buttons
- [x] Ergebnis-Karte mit farbigen Platzhalter-Chips, Zähler („n Begriffe geschwärzt“) und „Anpassen“-Button (EntityReviewSheet); großer Indigo-Gradient-Hauptbutton (52pt) mit Haptik & „Kopiert!“-Feedback; sekundärer ShareLink „Geschwärztes PDF teilen“
- [x] `RehydrateView` im gleichen Design-System: „KI-Antwort einfügen“-Button und sofortige Klartext-Vorschau beim Tippen

## Meilenstein 7: Projekt-Review, Bugfixes & UX-/Design-Feinschliff
- [x] `EntityReviewSheet` & `AnonymizerViewModel`: Deaktivierte Begriffe bleiben stabil & dedupliziert in der Prüfliste (wieder einschaltbar), „Anpassen“ immer erreichbar, eigene Begriffe mit Trefferanzahl & Wisch-Löschen
- [x] `AnonymizerEngine`: IBAN-Ende bereinigt (kein Verschlucken von `BIC`/`EUR`), mehr deutsche Telefonformate (`+49 (0) …`, `(030) …`, `030 / …`) & `St.-Nr.`, kein Namens-Merge über Zeilenumbrüche, höhere Priorität für eigene Begriffe, normalisierte Ausschlüsse & Single-Pass-Rückübersetzung mit Trefferzähler
- [x] `OCRService`, `PDFService` & `PDFRedactionExporter`: Zeilen-Gruppierung links-nach-rechts bei OCR, `PDFDocument.findString`-Fallback für umgebrochene/Ligatur-Treffer, sicherer Überstand der Schwärzungsbalken
- [x] `AnonymizerViewModel` & `Info.plist`: iOS-16-Zwischenablage-Fix (kein System-Paste-Prompt beim Rendern), Reset alter Ausschlüsse/Begriffe bei neuem Import, nicht-blockierender PDF-Export inkl. Temp-Datei-Bereinigung, erhaltene KI-Antwort beim Tab-Wechsel, `UILaunchScreen` & `onOpenURL` für PDFs
- [x] UI- & UX-Feinschliff (`DesignSystem`, `RootView`, `MainAnonymizerView`, `AnonymizedResultCard`, `RehydrateView`, `PlaceholderStyling`): Light/Dark-optimiertes Theme mit Continuous Corners, animierter Schritt-Umschalter mit Sitzungs-Indikator, Auto-Scroll zum Ergebnis, Tastatur-„Fertig“-Leiste, Dynamic-Type-Highlighting, direktes „Weiter zu 2. Rückübersetzen“ & automatischer „Kopiert!“-Reset

