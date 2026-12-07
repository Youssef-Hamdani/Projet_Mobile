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

struct EntrepriseBrouillon {
    var nom = ""
    var corpsMetier = ""
    var contact = ""
}

@Model final class Projet {
    @Attribute(.unique) var id: UUID
    var numero: String
    var nom: String
    var client: String
    var adresse: String
    var latitude: Double?
    var longitude: Double?
    var timeZoneIdentifier: String
    var prochainNumeroDef: Int
    var seuilPluieMM: Double
    var seuilFroidC: Double
    var seuilChaleurC: Double

    var position: PositionChantier? {
        guard let latitude, let longitude else { return nil }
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
}

@Model final class Entreprise {
    @Attribute(.unique) var id: UUID
    var nom: String
    var corpsMetier: String
    var contact: String

    init(id: UUID = UUID(), brouillon: EntrepriseBrouillon) {
        self.id = id
        nom = brouillon.nom
        corpsMetier = brouillon.corpsMetier
        contact = brouillon.contact
    }
}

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

struct PresenceBrouillon: Equatable {
    var entrepriseID: UUID
    var effectif: Int
}

struct JournalBrouillon {
    var travaux: String = ""
    var meteo: MeteoSaisie?
    var presences: [PresenceBrouillon] = []
}

@Model final class JournalChantier {
    @Attribute(.unique) var id: UUID
    @Attribute(.unique) var cleProjetJour: String
    var projetID: UUID
    var jour: String
    var travaux: String
    var meteo: MeteoSaisie?
    var signatureReference: String?
    var signeLe: Date?

    init(id: UUID = UUID(), projetID: UUID, jour: String, brouillon: JournalBrouillon) {
        self.id = id
        self.projetID = projetID
        self.jour = jour
        cleProjetJour = "\(projetID.uuidString):\(jour)"
        travaux = brouillon.travaux
        meteo = brouillon.meteo
    }
}

@Model final class Presence {
    @Attribute(.unique) var id: UUID
    var journalID: UUID
    var entrepriseID: UUID
    var effectif: Int

    init(id: UUID = UUID(), journalID: UUID, entrepriseID: UUID, effectif: Int) {
        self.id = id
        self.journalID = journalID
        self.entrepriseID = entrepriseID
        self.effectif = effectif
    }
}

enum GraviteDeficience: String, Codable, CaseIterable {
    case mineure, majeure, critique
}

enum StatutDeficience: String, Codable, CaseIterable {
    case ouverte, corrigee, verifiee

    var suivant: Self? {
        switch self {
        case .ouverte: .corrigee
        case .corrigee: .verifiee
        case .verifiee: nil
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
    @Attribute(.unique) var id: UUID
    var projetID: UUID
    var numero: Int
    var titre: String
    var details: String
    var gravite: GraviteDeficience
    var entrepriseID: UUID
    var echeance: Date
    @Relationship(deleteRule: .cascade, inverse: \PhotoDeficience.deficience)
    var photos: [PhotoDeficience] = []
    var latitude: Double
    var longitude: Double
    var statut: StatutDeficience
    var corrigeeLe: Date?

    var position: PositionChantier { PositionChantier(latitude: latitude, longitude: longitude) }
    var photoReferences: [String] { photos.map(\.cheminFichier) }
    var numeroAffiche: String { String(format: "D-%03d", numero) }
    // L'échéance est échue à partir du jour civil suivant dans le fuseau du projet.
    func estEnRetard(a date: Date = Date(), fuseau: String) -> Bool {
        statut == .ouverte && JourChantier.cle(pour: echeance, fuseau: fuseau) < JourChantier.cle(pour: date, fuseau: fuseau)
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
}

@Model final class PhotoDeficience {
    @Attribute(.unique) var id: UUID
    var cheminFichier: String
    var ajouteeLe: Date
    var deficience: Deficience?

    init(cheminFichier: String) {
        id = UUID()
        self.cheminFichier = cheminFichier
        ajouteeLe = .now
    }
}

enum JourChantier {
    static func cle(pour date: Date, fuseau: String) -> String {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = TimeZone(identifier: fuseau) ?? TimeZone(identifier: "America/Toronto")!
        let parties = calendrier.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parties.year!, parties.month!, parties.day!)
    }
}
