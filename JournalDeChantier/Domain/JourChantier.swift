import Foundation

enum JourChantier {
    // Le format YYYY-MM-DD se compare dans l’ordre chronologique des jours du chantier.
    static func cle(pour date: Date, fuseau: String) -> String {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = TimeZone(identifier: fuseau) ?? TimeZone(identifier: "America/Toronto")!
        let parties = calendrier.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parties.year!, parties.month!, parties.day!)
    }
}
