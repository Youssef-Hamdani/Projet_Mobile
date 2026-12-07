import Foundation
import SwiftData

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
    // Associe l’UUID du projet au jour civil sauvegardé, indépendamment du fuseau de l’appareil.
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

    // La présence d’une référence de signature verrouille les écritures, même si le fichier devient illisible.
    func appliquer(_ brouillon: JournalBrouillon, autorisation: MutationChantier) throws {
        guard signatureReference == nil else {
            throw ChantierErreur.journalSigne
        }
        travaux = brouillon.travaux
        meteo = brouillon.meteo
    }

    func signer(reference: String, autorisation: MutationChantier) throws {
        guard signatureReference == nil else {
            throw ChantierErreur.journalSigne
        }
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
