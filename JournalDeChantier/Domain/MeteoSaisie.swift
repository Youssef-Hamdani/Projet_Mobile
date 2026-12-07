import Foundation

enum SourceMeteo: String, Codable {
    case manuelle, api
}

struct MeteoSaisie: Codable, Equatable {
    var temperature: Double?
    var precipitations: Double?
    var conditions: String?
    var source: SourceMeteo
    var modifieeManuellement: Bool

    func estIntemperie(pour projet: Projet) -> Bool {
        if let precipitations, precipitations > projet.seuilPluieMM {
            return true
        }
        guard let temperature else {
            return false
        }
        return temperature < projet.seuilFroidC || temperature > projet.seuilChaleurC
    }
}
