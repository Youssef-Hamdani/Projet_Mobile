import Foundation

enum SourceMeteo: String, Codable { case manuelle, api }

struct MeteoSaisie: Codable, Equatable {
    var temperature: Double?
    var precipitations: Double?
    var conditions: String?
    var source: SourceMeteo
    var modifieeManuellement: Bool

    func estIntemperie(pour projet: Projet) -> Bool {
        (precipitations.map { $0 > projet.seuilPluieMM } ?? false)
            || (temperature.map { $0 < projet.seuilFroidC || $0 > projet.seuilChaleurC } ?? false)
    }
}
