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

@Model final class Entreprise {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var nom: String
    private(set) var corpsMetier: String
    private(set) var contact: String

    init(id: UUID = UUID(), brouillon: EntrepriseBrouillon) {
        self.id = id
        nom = brouillon.nom
        corpsMetier = brouillon.corpsMetier
        contact = brouillon.contact
    }

    func appliquer(_ brouillon: EntrepriseBrouillon, autorisation: MutationChantier) {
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
    @Attribute(.unique) private(set) var id: UUID
    @Attribute(.unique) private(set) var cleProjetJour: String
    private(set) var projetID: UUID
    private(set) var jour: String
    private(set) var travaux: String
    private(set) var meteo: MeteoSaisie?
    private(set) var signatureReference: String?
    private(set) var signeLe: Date?

    init(id: UUID = UUID(), projetID: UUID, jour: String, brouillon: JournalBrouillon) {
        self.id = id
        self.projetID = projetID
        self.jour = jour
        cleProjetJour = "\(projetID.uuidString):\(jour)"
        travaux = brouillon.travaux
        meteo = brouillon.meteo
    }

    func appliquer(_ brouillon: JournalBrouillon, autorisation: MutationChantier) throws {
        guard signatureReference == nil else { throw ChantierErreur.journalSigne }
        travaux = brouillon.travaux
        meteo = brouillon.meteo
    }

    func signer(reference: String, autorisation: MutationChantier) throws {
        guard signatureReference == nil else { throw ChantierErreur.journalSigne }
        signatureReference = reference
        signeLe = .now
    }
}

@Model final class Presence {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var journalID: UUID
    private(set) var entrepriseID: UUID
    private(set) var effectif: Int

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

    private(set) var position: PositionChantier { PositionChantier(latitude: latitude, longitude: longitude) }
    private(set) var photoReferences: [String] { photos.map(\.cheminFichier) }
    private(set) var numeroAffiche: String { String(format: "D-%03d", numero) }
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

    func joindre(_ photo: PhotoDeficience, autorisation: MutationChantier) {
        photos.append(photo)
    }

    func avancer(vers: StatutDeficience, autorisation: MutationChantier) throws {
        guard statut.suivant == vers else { throw ChantierErreur.transitionInvalide }
        statut = vers
        if vers == .corrigee { corrigeeLe = .now }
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

enum JourChantier {
    static func cle(pour date: Date, fuseau: String) -> String {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = TimeZone(identifier: fuseau) ?? TimeZone(identifier: "America/Toronto")!
        let parties = calendrier.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parties.year!, parties.month!, parties.day!)
    }
}
