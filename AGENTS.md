# Projekt: PromptSafe (iOS)
100 % lokale Offline-iOS-App (Swift 5.9+, SwiftUI, iOS 16.0+) zur On-Device-Anonymisierung von Texten, Bildern und PDFs vor der Nutzung in KI-Tools.

## Verbindliche Regeln für alle KI-Agenten
1. **Kein Over-Engineering:** Bearbeite ausschließlich die Dateien, die für den aktuellen Schritt in `PLAN.md` nötig sind. Baue keine unaufgeforderten Extra-Features ein.
2. **Keine Riesen-Dateien:** Halte Dateien modular (max. ~250 Zeilen). Trenne Logik (`Services/`) strikt von der Oberfläche (`Views/`).
3. **100 % Offline:** Keine externen APIs, keine Netzwerk-Requests, keine Drittanbieter-SDKs. Nutze nur native Apple-Frameworks (`Vision`, `PDFKit`, `NaturalLanguage`, `Foundation`, `SwiftUI`).
4. **Saubere Commits:** Fasse Änderungen eines Arbeitsschritts in einem einzigen sauberen Branch/Pull Request zusammen – keine endlosen Mini-Patch-Ketten.
5. **Status pflegen:** Hake abgeschlossene Punkte in `PLAN.md` mit `[x]` ab, bevor du den Pull Request erstellst.
