import Foundation
import SwiftData

enum GraviteDeficience: String, Codable, CaseIterable {
    case mineure, majeure, critique
}

enum StatutDeficience: String, Codable, CaseIterable {
    case ouverte, corrigee, verifiee

    var suivant: Self? {
        switch self {
        case .ouverte:
            .corrigee
        case .corrigee:
            .verifiee
        case .verifiee:
            nil
        }
    }
}

struct DeficienceBrouillon {
    var titre: String
    var details: String
    var gravite: GraviteDeficience
    var entrepriseID: UUID
    var echeance: Date
    var photoReferences: [String]
    var position: PositionChantier
}

@Model final class Deficience {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var projetID: UUID
    private(set) var numero: Int
    private(set) var titre: String
    private(set) var details: String
    private(set) var gravite: GraviteDeficience
    private(set) var entrepriseID: UUID
    private(set) var echeance: Date
    @Relationship(deleteRule: .cascade, inverse: \PhotoDeficience.deficience)
    private(set) var photos: [PhotoDeficience] = []
    private(set) var latitude: Double
    private(set) var longitude: Double
    private(set) var statut: StatutDeficience
    private(set) var corrigeeLe: Date?

    var position: PositionChantier {
        PositionChantier(latitude: latitude, longitude: longitude)
    }
    var photoReferences: [String] {
        photos.map(\.cheminFichier)
    }
    var numeroAffiche: String {
        String(format: "D-%03d", numero)
    }
    // L'échéance est échue à partir du jour civil suivant dans le fuseau du projet.
    func estEnRetard(a date: Date = Date(), fuseau: String) -> Bool {
        guard statut == .ouverte else {
            return false
        }
        let jourEcheance = JourChantier.cle(pour: echeance, fuseau: fuseau)
        let jourCourant = JourChantier.cle(pour: date, fuseau: fuseau)
        return jourEcheance < jourCourant
    }

    init(id: UUID = UUID(), projetID: UUID, numero: Int, brouillon: DeficienceBrouillon) {
        self.id = id
        self.projetID = projetID
        self.numero = numero
        titre = brouillon.titre
        details = brouillon.details
        gravite = brouillon.gravite
        entrepriseID = brouillon.entrepriseID
        echeance = brouillon.echeance
        latitude = brouillon.position.latitude
        longitude = brouillon.position.longitude
        statut = .ouverte
    }

    func joindre(_ photo: PhotoDeficience, autorisation: MutationChantier) {
        photos.append(photo)
    }

    func avancer(vers: StatutDeficience, autorisation: MutationChantier) throws {
        guard statut.suivant == vers else {
            throw ChantierErreur.transitionInvalide
        }
        statut = vers
        if vers == .corrigee {
            corrigeeLe = .now
        }
    }
}

@Model final class PhotoDeficience {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var cheminFichier: String
    private(set) var ajouteeLe: Date
    var deficience: Deficience?

    init(cheminFichier: String) {
        id = UUID()
        self.cheminFichier = cheminFichier
        ajouteeLe = .now
    }
}
