import SwiftUI

@MainActor
struct EntityReviewSheet: View {
    @ObservedObject var model: AnonymizerViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var newTerm = ""
    @State private var newTermCategory: EntityCategory = .person

    var body: some View {
        NavigationStack {
            List {
                detectedSection
                customTermsSection
                addCustomTermSection
            }
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Begriffe prüfen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private var detectedSection: some View {
        let items = model.reviewableEntities
        let activeCount = items.filter(\.isRedacted).count

        return Section {
            if items.isEmpty {
                Text("Keine automatisch erkannten Begriffe. Unten kannst du eigene Wörter manuell zur Schwärzung hinzufügen.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                ForEach(items) { item in
                    detectedRow(item)
                }
            }
        } header: {
            if items.isEmpty {
                Text("Erkannte Begriffe")
            } else {
                Text("Erkannte Begriffe (\(activeCount)/\(items.count) aktiv)")
            }
        } footer: {
            if !items.isEmpty {
                Text("Deaktivierte Begriffe bleiben im Klartext erhalten und können jederzeit wieder eingeschaltet werden.")
            }
        }
    }

    private func detectedRow(_ item: ReviewableEntity) -> some View {
        let color = PlaceholderStyling.chipColor(item.entity.category)
        return Toggle(isOn: Binding(
            get: { item.isRedacted },
            set: { _ in model.toggleEntityRedaction(item.entity) }
        )) {
            HStack(spacing: 10) {
                Image(systemName: item.entity.category.iconName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(item.isRedacted ? color : Color.secondary)
                    .frame(width: 28, height: 28)
                    .background((item.isRedacted ? color : Color.secondary).opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(verbatim: item.entity.value)
                            .strikethrough(!item.isRedacted, color: .secondary)
                            .foregroundStyle(item.isRedacted ? Color.primary : Color.secondary)
                        if item.occurrenceCount > 1 {
                            Text("×\(item.occurrenceCount)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.14), in: Capsule())
                        }
                    }

                    if let placeholder = item.activePlaceholder {
                        Text("\(item.entity.category.displayName) · \(placeholder)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(item.entity.category.displayName) · Freigegeben")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .tint(PromptSafeTheme.brandAccent)
    }

    @ViewBuilder
    private var customTermsSection: some View {
        if !model.customTerms.isEmpty {
            Section("Eigene Begriffe") {
                ForEach(model.customTerms) { term in
                    let color = PlaceholderStyling.chipColor(term.category)
                    let matches = model.customTermMatchCount(term)
                    HStack(spacing: 10) {
                        Image(systemName: term.category.iconName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(color)
                            .frame(width: 28, height: 28)
                            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: term.value)
                            HStack(spacing: 4) {
                                Text(term.category.displayName)
                                Text("·")
                                Text(matches > 0 ? "\(matches)× gefunden" : "Nicht im Text gefunden")
                                    .foregroundStyle(matches > 0 ? Color.secondary : Color.orange)
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button(role: .destructive) {
                            model.removeCustomTerm(term)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Begriff \(term.value) entfernen")
                    }
                }
                .onDelete { offsets in
                    let termsToRemove = offsets.map { model.customTerms[$0] }
                    for term in termsToRemove {
                        model.removeCustomTerm(term)
                    }
                }
            }
        }
    }

    private var addCustomTermSection: some View {
        Section("Eigenen Begriff hinzufügen") {
            TextField("z. B. Firmenname, Straße oder Projekt", text: $newTerm)
                .submitLabel(.done)
                .onSubmit {
                    submitNewTerm()
                }
                .accessibilityLabel("Neuer Begriff")

            Picker("Kategorie", selection: $newTermCategory) {
                ForEach(EntityCategory.allCases, id: \.self) { category in
                    Label(category.displayName, systemImage: category.iconName)
                        .tag(category)
                }
            }
            .pickerStyle(.menu)
            .accessibilityLabel("Kategorie")

            Button {
                submitNewTerm()
            } label: {
                Label("Zur Schwärzung hinzufügen", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(PromptSafeTheme.brandAccent)
            .disabled(newTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func submitNewTerm() {
        let trimmed = newTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        model.addCustomTerm(value: trimmed, category: newTermCategory)
        newTerm = ""
    }
}
