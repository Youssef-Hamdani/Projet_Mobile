import Foundation

final class SiteJournalStore: ObservableObject {
    @Published private(set) var entries: [JournalEntry]

    init(entries: [JournalEntry] = SiteJournalStore.previewEntries) {
        self.entries = entries.sorted { $0.date > $1.date }
    }

    func add(siteName: String, summary: String, weather: JournalEntry.Weather) {
        let entry = JournalEntry(id: UUID(), date: .now, siteName: siteName, summary: summary, weather: weather)
        entries.insert(entry, at: 0)
    }

    static let previewEntries = [
        JournalEntry(id: UUID(), date: .now, siteName: "Résidence des Pins", summary: "Coulage de la dalle du rez-de-chaussée.", weather: .sunny),
        JournalEntry(id: UUID(), date: Calendar.current.date(byAdding: .day, value: -1, to: .now)!, siteName: "École du Parc", summary: "Pose des cloisons intérieures.", weather: .cloudy)
    ]
}
