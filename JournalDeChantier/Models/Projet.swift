import Foundation
import SwiftData

struct PositionChantier: Codable, Equatable {
    var latitude: Double
    var longitude: Double
}

struct ProjetBrouillon {
    var numero = ""
    var nom = ""
    var client = ""
    var adresse = ""
    var position: PositionChantier?
    var timeZoneIdentifier = "America/Toronto"
    var seuilPluieMM: Double = 10
    var seuilFroidC: Double = -20
    var seuilChaleurC: Double = 35
}

@Model final class Projet {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var numero: String
    private(set) var nom: String
    private(set) var client: String
    private(set) var adresse: String
    private(set) var latitude: Double?
    private(set) var longitude: Double?
    private(set) var timeZoneIdentifier: String
    private(set) var prochainNumeroDef: Int
    private(set) var seuilPluieMM: Double
    private(set) var seuilFroidC: Double
    private(set) var seuilChaleurC: Double

    var position: PositionChantier? {
        guard let latitude, let longitude else {
            return nil
        }
        return PositionChantier(latitude: latitude, longitude: longitude)
    }

    init(id: UUID = UUID(), brouillon: ProjetBrouillon) {
        self.id = id
        numero = brouillon.numero
        nom = brouillon.nom
        client = brouillon.client
        adresse = brouillon.adresse
        latitude = brouillon.position?.latitude
        longitude = brouillon.position?.longitude
        timeZoneIdentifier = brouillon.timeZoneIdentifier
        prochainNumeroDef = 1
        seuilPluieMM = brouillon.seuilPluieMM
        seuilFroidC = brouillon.seuilFroidC
        seuilChaleurC = brouillon.seuilChaleurC
    }

    func appliquer(_ brouillon: ProjetBrouillon, autorisation: MutationChantier) {
        numero = brouillon.numero
        nom = brouillon.nom
        client = brouillon.client
        adresse = brouillon.adresse
        latitude = brouillon.position?.latitude
        longitude = brouillon.position?.longitude
        timeZoneIdentifier = brouillon.timeZoneIdentifier
        seuilPluieMM = brouillon.seuilPluieMM
        seuilFroidC = brouillon.seuilFroidC
        seuilChaleurC = brouillon.seuilChaleurC
    }

    func attribuerNumero(autorisation: MutationChantier) throws -> Int {
        guard prochainNumeroDef > 0, prochainNumeroDef < Int.max else {
            throw ChantierErreur.champInvalide("numéro")
        }
        let numero = prochainNumeroDef
        prochainNumeroDef += 1
        return numero
    }
}
