import PhotosUI
import SwiftUI
import UIKit

@MainActor
struct MainAnonymizerView: View {
    @EnvironmentObject private var model: AnonymizerViewModel
    let onSwitchToRehydrate: () -> Void

    @FocusState private var isInputFocused: Bool
    @State private var photo: PhotosPickerItem?
    @State private var isPickingPDF = false
    @State private var isReviewingEntities = false
    @State private var copied = false
    @State private var copyResetTask: Task<Void, Never>?
    @State private var clipboardEmptyHint = false
    @State private var clipboardHintTask: Task<Void, Never>?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    inputCard
                    if model.isBusy {
                        busyCard
                    }
                    if let session = model.session {
                        AnonymizedResultCard(
                            session: session,
                            isPreparingPDF: model.isPreparingPDF,
                            redactedPDFURL: model.redactedPDFURL,
                            pdfExportError: model.pdfExportError,
                            copied: copied,
                            onReview: { isReviewingEntities = true },
                            onCopy: { copyToClipboard(session.anonymizedText) },
                            onRetryPDF: { model.retryPDFExport() },
                            onSwitchToRehydrate: onSwitchToRehydrate
                        )
                        .id("resultCard")
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .frame(maxWidth: 680)
                .padding(.horizontal)
                .padding(.top, 4)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: model.session?.id) { newId in
                copied = false
                copyResetTask?.cancel()
                if newId != nil {
                    isInputFocused = false
                    withAnimation(.easeOut(duration: 0.3)) {
                        proxy.scrollTo("resultCard", anchor: .top)
                    }
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") {
                    isInputFocused = false
                }
                .fontWeight(.semibold)
            }
        }
        .onChange(of: photo) { item in
            guard let item else { return }
            Task {
                await model.importScreenshot { try await item.loadTransferable(type: Data.self) }
                photo = nil
            }
        }
        .sheet(isPresented: $isPickingPDF) {
            PDFDocumentPicker(
                onPick: { url in
                    isPickingPDF = false
                    Task { await model.importPDF(at: url) }
                },
                onCancel: {
                    isPickingPDF = false
                }
            )
        }
        .sheet(isPresented: $isReviewingEntities) {
            EntityReviewSheet(model: model)
        }
        .alert("Vorgang fehlgeschlagen", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Originaltext")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    if !model.pasteFromClipboard() {
                        showClipboardEmptyHint()
                    }
                } label: {
                    Label(clipboardEmptyHint ? "Leer" : "Einfügen", systemImage: "doc.on.clipboard")
                }
                .buttonStyle(CompactChipButtonStyle(tint: clipboardEmptyHint ? .secondary : PromptSafeTheme.brandAccent))
                .disabled(model.isBusy)

                if !model.inputText.isEmpty {
                    Button {
                        model.editInput("")
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Text leeren")
                }
            }

            if let source = model.sourceInfo {
                HStack(spacing: 6) {
                    Image(systemName: source.iconName)
                        .font(.caption.weight(.semibold))
                    Text(source.label)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                }
                .foregroundStyle(PromptSafeTheme.brandAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(PromptSafeTheme.brandAccent.opacity(0.1), in: Capsule())
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: Binding(get: { model.inputText }, set: model.editInput))
                    .focused($isInputFocused)
                    .scrollContentBackground(.hidden)
                    .font(.callout.monospaced())
                    .frame(minHeight: 150)
                    .accessibilityLabel("Originaltext")
                if model.inputText.isEmpty {
                    Text("Sensiblen Text hier einfügen oder Screenshot / PDF importieren …")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .padding(8)
            .editorBoxStyle(isFocused: isInputFocused)

            HStack(spacing: 10) {
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Screenshot", systemImage: "photo")
                }
                .buttonStyle(SecondaryButtonStyle())

                Button {
                    isInputFocused = false
                    isPickingPDF = true
                } label: {
                    Label("PDF wählen", systemImage: "doc.text")
                }
                .buttonStyle(SecondaryButtonStyle())
            }

            Button {
                isInputFocused = false
                Task { await model.anonymize() }
            } label: {
                Label("Text anonymisieren", systemImage: "shield.lefthalf.filled")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!model.canAnonymize)
        }
        .cardStyle()
        .disabled(model.isBusy)
    }

    private var busyCard: some View {
        HStack(spacing: 12) {
            ProgressView()
            Text("Wird lokal verarbeitet …")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .cardStyle()
    }

    private func copyToClipboard(_ text: String) {
        model.copyLocally(text)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        copied = true
        copyResetTask?.cancel()
        copyResetTask = Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            copied = false
        }
    }

    private func showClipboardEmptyHint() {
        clipboardEmptyHint = true
        clipboardHintTask?.cancel()
        clipboardHintTask = Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            clipboardEmptyHint = false
        }
    }
}
