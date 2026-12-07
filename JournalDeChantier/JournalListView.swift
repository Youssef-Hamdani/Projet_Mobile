import SwiftUI

struct JournalListView: View {
    @EnvironmentObject private var store: SiteJournalStore
    @State private var isPresentingNewEntry = false

    var body: some View {
        NavigationStack {
            Group {
                if store.entries.isEmpty {
                    ContentUnavailableView("Aucune entrée", systemImage: "book.closed", description: Text("Ajoutez le premier rapport de chantier."))
                } else {
                    List(store.entries) { entry in
                        JournalEntryRow(entry: entry)
                    }
                }
            }
            .navigationTitle("Journal de chantier")
            .toolbar {
                Button("Ajouter", systemImage: "plus") { isPresentingNewEntry = true }
                    .accessibilityIdentifier("addEntryButton")
            }
            .sheet(isPresented: $isPresentingNewEntry) {
                NewJournalEntryView()
            }
        }
    }
}

private struct JournalEntryRow: View {
    let entry: JournalEntry

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.weather.symbol)
                .foregroundStyle(.orange)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.siteName).font(.headline)
                Text(entry.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                Text(entry.date, format: .dateTime.day().month().year())
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct NewJournalEntryView: View {
    @EnvironmentObject private var store: SiteJournalStore
    @Environment(\.dismiss) private var dismiss
    @State private var siteName = ""
    @State private var summary = ""
    @State private var weather: JournalEntry.Weather = .sunny

    var body: some View {
        NavigationStack {
            Form {
                TextField("Chantier", text: $siteName)
                    .accessibilityIdentifier("siteNameField")
                TextField("Résumé des travaux", text: $summary, axis: .vertical)
                    .lineLimit(3...6)
                Picker("Météo", selection: $weather) {
                    ForEach(JournalEntry.Weather.allCases) { weather in
                        Text(weather.rawValue).tag(weather)
                    }
                }
            }
            .navigationTitle("Nouveau rapport")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        store.add(siteName: siteName, summary: summary, weather: weather)
                        dismiss()
                    }
                    .disabled(siteName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
