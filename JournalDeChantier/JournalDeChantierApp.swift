import SwiftUI

@main
struct JournalDeChantierApp: App {
    @StateObject private var store = SiteJournalStore()

    var body: some Scene {
        WindowGroup {
            JournalListView()
                .environmentObject(store)
        }
    }
}
