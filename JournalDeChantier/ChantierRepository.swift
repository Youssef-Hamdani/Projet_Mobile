import Foundation
import SwiftData

enum ChantierErreur: LocalizedError {
    case champInvalide(String)
    case introuvable
    case journalDejaExistant
    case journalSigne
    case transitionInvalide

    var errorDescription: String? {
        switch self {
        case .champInvalide(let champ): return "Valeur invalide : \(champ)."
        case .introuvable: return "L’élément demandé est introuvable."
        case .journalDejaExistant: return "Un journal existe déjà pour cette journée."
        case .journalSigne: return "Ce journal signé ne peut plus être modifié."
        case .transitionInvalide: return "Cette transition de statut est interdite."
        }
    }
}

@MainActor protocol ProjetRepository {
    func listerProjets() throws -> [Projet]
    func projet(id: UUID) throws -> Projet?
    @discardableResult func enregistrerProjet(id: UUID?, brouillon: ProjetBrouillon) throws -> Projet
}

@MainActor protocol EntrepriseRepository {
    func listerEntreprises() throws -> [Entreprise]
    @discardableResult func enregistrerEntreprise(id: UUID?, brouillon: EntrepriseBrouillon) throws -> Entreprise
}

@MainActor protocol JournalRepository {
    func journal(projetID: UUID, jour: String) throws -> JournalChantier?
    func listerJournaux(projetID: UUID) throws -> [JournalChantier]
    func listerPresences(journalID: UUID) throws -> [Presence]
    @discardableResult func enregistrerJournal(id: UUID?, projetID: UUID, jour: String, brouillon: JournalBrouillon) throws -> JournalChantier
    func signerJournal(id: UUID, reference: String) throws
}

@MainActor protocol DeficienceRepository {
    func listerDeficiences(projetID: UUID) throws -> [Deficience]
    @discardableResult func creerDeficience(projetID: UUID, brouillon: DeficienceBrouillon) throws -> Deficience
    func transitionDeficience(id: UUID, vers: StatutDeficience) throws
    func supprimerDeficience(id: UUID) throws
}

@MainActor final class SwiftDataChantierRepository: ProjetRepository, EntrepriseRepository, JournalRepository, DeficienceRepository {
    let context: ModelContext
    let fichiers: FichiersChantier
    init(context: ModelContext, fichiers: FichiersChantier) { self.context = context; self.fichiers = fichiers }

    func listerProjets() throws -> [Projet] {
        try context.fetch(FetchDescriptor<Projet>()).sorted { $0.nom.localizedStandardCompare($1.nom) == .orderedAscending }
    }

    func projet(id: UUID) throws -> Projet? {
        try context.fetch(FetchDescriptor<Projet>()).first { $0.id == id }
    }

    @discardableResult func enregistrerProjet(id: UUID?, brouillon: ProjetBrouillon) throws -> Projet {
        try validerTexte(brouillon.numero, champ: "numéro")
        try validerTexte(brouillon.nom, champ: "nom")
        try validerTexte(brouillon.client, champ: "client")
        try validerTexte(brouillon.adresse, champ: "adresse")
        guard TimeZone(identifier: brouillon.timeZoneIdentifier) != nil else { throw ChantierErreur.champInvalide("fuseau horaire") }
        if let p = brouillon.position {
            guard (-90...90).contains(p.latitude), (-180...180).contains(p.longitude) else { throw ChantierErreur.champInvalide("coordonnées") }
        }
        guard brouillon.seuilPluieMM.isFinite, brouillon.seuilPluieMM >= 0,
              brouillon.seuilFroidC.isFinite, brouillon.seuilChaleurC.isFinite,
              brouillon.seuilFroidC <= brouillon.seuilChaleurC else { throw ChantierErreur.champInvalide("seuils météo") }
        let modele: Projet
        if let id {
            guard let existant = try projet(id: id) else { throw ChantierErreur.introuvable }
            modele = existant
            modele.numero = brouillon.numero
            modele.nom = brouillon.nom
            modele.client = brouillon.client
            modele.adresse = brouillon.adresse
            modele.latitude = brouillon.position?.latitude
            modele.longitude = brouillon.position?.longitude
            modele.timeZoneIdentifier = brouillon.timeZoneIdentifier
            modele.seuilPluieMM = brouillon.seuilPluieMM
            modele.seuilFroidC = brouillon.seuilFroidC
            modele.seuilChaleurC = brouillon.seuilChaleurC
        } else {
            modele = Projet(brouillon: brouillon)
            context.insert(modele)
        }
        try sauvegarder()
        return modele
    }

    func listerEntreprises() throws -> [Entreprise] {
        try context.fetch(FetchDescriptor<Entreprise>()).sorted { $0.nom.localizedStandardCompare($1.nom) == .orderedAscending }
    }

    @discardableResult func enregistrerEntreprise(id: UUID?, brouillon: EntrepriseBrouillon) throws -> Entreprise {
        try validerTexte(brouillon.nom, champ: "nom")
        try validerTexte(brouillon.corpsMetier, champ: "corps de métier")
        try validerTexte(brouillon.contact, champ: "contact")
        let modele: Entreprise
        if let id {
            guard let existant = try listerEntreprises().first(where: { $0.id == id }) else { throw ChantierErreur.introuvable }
            modele = existant
            modele.nom = brouillon.nom
            modele.corpsMetier = brouillon.corpsMetier
            modele.contact = brouillon.contact
        } else {
            modele = Entreprise(brouillon: brouillon)
            context.insert(modele)
        }
        try sauvegarder()
        return modele
    }

    func sauvegarder() throws {
        do { try context.save() } catch { context.rollback(); throw error }
    }

    func validerTexte(_ valeur: String, champ: String) throws {
        guard !valeur.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ChantierErreur.champInvalide(champ) }
    }

    func journal(projetID: UUID, jour: String) throws -> JournalChantier? {
        try context.fetch(FetchDescriptor<JournalChantier>()).first { $0.projetID == projetID && $0.jour == jour }
    }

    func listerJournaux(projetID: UUID) throws -> [JournalChantier] {
        try context.fetch(FetchDescriptor<JournalChantier>()).filter { $0.projetID == projetID }.sorted { $0.jour > $1.jour }
    }

    func listerPresences(journalID: UUID) throws -> [Presence] {
        try context.fetch(FetchDescriptor<Presence>()).filter { $0.journalID == journalID }
    }

    @discardableResult func enregistrerJournal(id: UUID?, projetID: UUID, jour: String, brouillon: JournalBrouillon) throws -> JournalChantier {
        guard try projet(id: projetID) != nil else { throw ChantierErreur.introuvable }
        guard jourValide(jour) else { throw ChantierErreur.champInvalide("jour") }
        let entreprises = try listerEntreprises()
        let ids = Set(entreprises.map(\.id))
        var presentes = Set<UUID>()
        for presence in brouillon.presences {
            guard ids.contains(presence.entrepriseID), presence.effectif >= 0,
                  presentes.insert(presence.entrepriseID).inserted else { throw ChantierErreur.champInvalide("présences") }
        }
        if let meteo = brouillon.meteo {
            guard meteo.temperature?.isFinite != false, meteo.precipitations?.isFinite != false,
                  meteo.precipitations.map({ $0 >= 0 }) != false else { throw ChantierErreur.champInvalide("météo") }
        }
        let existant = try journal(projetID: projetID, jour: jour)
        if existant?.signatureReference != nil { throw ChantierErreur.journalSigne }
        if let id {
            guard existant?.id == id else { throw ChantierErreur.introuvable }
        } else if existant != nil {
            throw ChantierErreur.journalDejaExistant
        }
        let anciennes = try existant.map { try listerPresences(journalID: $0.id) } ?? []
        let modele: JournalChantier
        if let existant {
            modele = existant
            modele.travaux = brouillon.travaux
            modele.meteo = brouillon.meteo
        } else {
            modele = JournalChantier(projetID: projetID, jour: jour, brouillon: brouillon)
            context.insert(modele)
        }
        for presence in anciennes { context.delete(presence) }
        for presence in brouillon.presences {
            context.insert(Presence(journalID: modele.id, entrepriseID: presence.entrepriseID, effectif: presence.effectif))
        }
        try sauvegarder()
        return modele
    }

    func signerJournal(id: UUID, reference: String) throws {
        guard let modele = try context.fetch(FetchDescriptor<JournalChantier>()).first(where: { $0.id == id }) else { throw ChantierErreur.introuvable }
        guard modele.signatureReference == nil else { throw ChantierErreur.journalSigne }
        guard fichiers.existe(reference) else { throw ChantierErreur.champInvalide("signature") }
        modele.signatureReference = reference
        modele.signeLe = .now
        try sauvegarder()
    }

    func listerDeficiences(projetID: UUID) throws -> [Deficience] {
        try context.fetch(FetchDescriptor<Deficience>()).filter { $0.projetID == projetID }.sorted { $0.numero < $1.numero }
    }

    @discardableResult func creerDeficience(projetID: UUID, brouillon: DeficienceBrouillon) throws -> Deficience {
        guard let projet = try projet(id: projetID) else { throw ChantierErreur.introuvable }
        guard try listerEntreprises().contains(where: { $0.id == brouillon.entrepriseID }) else { throw ChantierErreur.introuvable }
        try validerTexte(brouillon.titre, champ: "titre")
        try validerTexte(brouillon.details, champ: "description")
        guard !brouillon.photoReferences.isEmpty, brouillon.photoReferences.allSatisfy({ fichiers.existe($0) }) else { throw ChantierErreur.champInvalide("photos") }
        guard (-90...90).contains(brouillon.position.latitude), (-180...180).contains(brouillon.position.longitude) else { throw ChantierErreur.champInvalide("coordonnées") }
        guard projet.prochainNumeroDef > 0, projet.prochainNumeroDef < Int.max else { throw ChantierErreur.champInvalide("numéro") }
        let modele = Deficience(projetID: projetID, numero: projet.prochainNumeroDef, brouillon: brouillon)
        projet.prochainNumeroDef += 1
        context.insert(modele)
        for reference in brouillon.photoReferences {
            let photo = PhotoDeficience(cheminFichier: reference)
            context.insert(photo)
            modele.photos.append(photo)
        }
        try sauvegarder()
        return modele
    }

    func transitionDeficience(id: UUID, vers: StatutDeficience) throws {
        guard let modele = try context.fetch(FetchDescriptor<Deficience>()).first(where: { $0.id == id }) else { throw ChantierErreur.introuvable }
        guard modele.statut.suivant == vers else { throw ChantierErreur.transitionInvalide }
        modele.statut = vers
        if vers == .corrigee { modele.corrigeeLe = .now }
        try sauvegarder()
    }

    func supprimerDeficience(id: UUID) throws {
        let fiches = try context.fetch(FetchDescriptor<Deficience>())
        guard let fiche = fiches.first(where: { $0.id == id }) else { throw ChantierErreur.introuvable }
        let referencesConservees = Set(fiches.lazy.filter { $0.id != id }.flatMap(\.photoReferences))
        let fichiersASupprimer = fiche.photoReferences.filter { !referencesConservees.contains($0) }
        context.delete(fiche)
        try sauvegarder()
        for reference in fichiersASupprimer {
            fichiers.supprimer(reference)
        }
    }

    private func jourValide(_ jour: String) -> Bool {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = TimeZone(secondsFromGMT: 0)!
        format.dateFormat = "yyyy-MM-dd"
        format.isLenient = false
        guard let date = format.date(from: jour) else { return false }
        return format.string(from: date) == jour
    }
}
