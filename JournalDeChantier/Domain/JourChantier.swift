import Foundation

enum JourChantier {
    // Convertir l’instant en jour civil dans le fuseau du chantier. Le format année-mois-jour
    // permet ensuite de trier les clés sans les reconvertir en dates.
    static func cle(pour date: Date, fuseau: String) -> String {
        var calendrier = Calendar(identifier: .gregorian)
        let fuseauChantier = TimeZone(identifier: fuseau) ?? TimeZone(identifier: "America/Toronto")!
        calendrier.timeZone = fuseauChantier

        let composants = calendrier.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", composants.year!, composants.month!, composants.day!)
    }
}
