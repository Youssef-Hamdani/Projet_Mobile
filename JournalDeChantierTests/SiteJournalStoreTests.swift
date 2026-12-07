import XCTest
@testable import JournalDeChantier

final class SiteJournalStoreTests: XCTestCase {
    func testAddPlacesNewEntryFirst() {
        let existing = JournalEntry(id: UUID(), date: .distantPast, siteName: "Ancien", summary: "Rapport", weather: .cloudy)
        let store = SiteJournalStore(entries: [existing])

        store.add(siteName: "Nouveau", summary: "Fondations", weather: .sunny)

        XCTAssertEqual(store.entries.count, 2)
        XCTAssertEqual(store.entries.first?.siteName, "Nouveau")
    }
}
