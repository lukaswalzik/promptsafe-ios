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
                if let session = model.session {
                    Section {
                        ForEach(session.entities) { entity in
                            Toggle(isOn: Binding(
                                get: { !model.isEntityExcluded(entity) },
                                set: { _ in model.toggleEntityRedaction(entity) }
                            )) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: entity.value)
                                    Text("\(entity.category.displayName) · \(entity.placeholder)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } header: {
                        Text("Erkannte Begriffe")
                    } footer: {
                        Text("Deaktivierte Begriffe bleiben im anonymisierten Text erhalten.")
                    }
                }

                if !model.customTerms.isEmpty {
                    Section("Eigene Begriffe") {
                        ForEach(model.customTerms) { term in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: term.value)
                                    Text(term.category.displayName)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    model.removeCustomTerm(term)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Begriff \(term.value) entfernen")
                            }
                        }
                    }
                }

                Section("Eigenen Begriff hinzufügen") {
                    TextField("Begriff", text: $newTerm)
                        .accessibilityLabel("Neuer Begriff")
                    Picker("Kategorie", selection: $newTermCategory) {
                        ForEach(EntityCategory.allCases, id: \.self) { category in
                            Text(category.displayName).tag(category)
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityLabel("Kategorie")
                    Button {
                        model.addCustomTerm(value: newTerm, category: newTermCategory)
                        newTerm = ""
                    } label: {
                        Label("Zur Schwärzung hinzufügen", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(newTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("Begriffe prüfen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}
