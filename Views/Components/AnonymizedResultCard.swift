import SwiftUI
import UIKit

@MainActor
struct AnonymizedResultCard: View {
    let session: AnonymizationSession
    let isPreparingPDF: Bool
    let redactedPDFURL: URL?
    let pdfExportError: String?
    let copied: Bool
    let onReview: () -> Void
    let onCopy: () -> Void
    let onRetryPDF: () -> Void
    let onSwitchToRehydrate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Anonymisierter Text")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: onReview) {
                    Label("Anpassen", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(CompactChipButtonStyle())
            }

            statusPill

            Text(PlaceholderStyling.highlightedText(session.anonymizedText, entities: session.entities))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .textSelection(.enabled)
                .editorBoxStyle()

            if !session.entities.isEmpty {
                PlaceholderChipsView(entities: session.entities, onTap: onReview)
            }

            Button(action: onCopy) {
                Label(copied ? "In Zwischenablage kopiert!" : "Anonymisierten Text kopieren",
                      systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
            }
            .buttonStyle(PrimaryButtonStyle(isSuccess: copied))
            .animation(.easeInOut(duration: 0.2), value: copied)

            pdfExportSection

            Button(action: onSwitchToRehydrate) {
                Label("Weiter zu 2. Rückübersetzen", systemImage: "arrow.right.circle")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .cardStyle()
    }

    private var statusPill: some View {
        let count = session.entities.count
        let tint: Color = count > 0 ? PromptSafeTheme.brandAccent : .secondary
        let icon = count > 0 ? "checkmark.shield.fill" : "info.circle"
        let label = count == 0
            ? "Keine sensiblen Stellen erkannt – über „Anpassen“ manuell ergänzen"
            : (count == 1 ? "1 sensible Stelle geschwärzt" : "\(count) sensible Stellen geschwärzt")

        return HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
            Text(label)
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tint.opacity(0.12), in: Capsule())
    }

    @ViewBuilder
    private var pdfExportSection: some View {
        if isPreparingPDF {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("Geschwärztes PDF wird erstellt …")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 6)
        } else if let url = redactedPDFURL {
            ShareLinkButton(item: url, subject: Text("Geschwärztes PDF")) {
                Label("Geschwärztes PDF teilen", systemImage: "square.and.arrow.up")
            }
        } else if let pdfError = pdfExportError {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(pdfError)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Erneut", action: onRetryPDF)
                    .buttonStyle(CompactChipButtonStyle(tint: .orange))
            }
            .padding(10)
            .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}
