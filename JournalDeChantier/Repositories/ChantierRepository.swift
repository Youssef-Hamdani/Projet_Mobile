import Foundation
import SwiftData

/// Les méthodes métier des modèles exigent cette autorisation pour protéger leurs invariants.
/// Son initialiseur `fileprivate` réserve sa création aux commandes de ce fichier.
struct MutationChantier {
    fileprivate init() {}
}

enum ChantierErreur: LocalizedError {
    case champInvalide(String)
    case introuvable
    case journalDejaExistant
    case journalSigne
    case transitionInvalide

    var errorDescription: String? {
        switch self {
        case .champInvalide(let champ):
            return "Valeur invalide : \(champ)."
        case .introuvable:
            return "L’élément demandé est introuvable."
        case .journalDejaExistant:
            return "Un journal existe déjà pour cette journée."
        case .journalSigne:
            return "Ce journal signé ne peut plus être modifié."
        case .transitionInvalide:
            return "Cette transition de statut est interdite."
        }
    }
}

// Chaque écran reçoit le contrat dont il a besoin. L’application injecte le dépôt SwiftData
// et les tests peuvent fournir une autre implémentation sans changer l’écran.
@MainActor
protocol ProjetRepository {
    func listerProjets() throws -> [Projet]
    func projet(id: UUID) throws -> Projet?
    @discardableResult
    func enregistrerProjet(id: UUID?, brouillon: ProjetBrouillon) throws -> Projet
}

@MainActor
protocol EntrepriseRepository {
    func listerEntreprises() throws -> [Entreprise]
    @discardableResult
    func enregistrerEntreprise(id: UUID?, brouillon: EntrepriseBrouillon) throws -> Entreprise
}

@MainActor
protocol JournalRepository {
    func journal(projetID: UUID, jour: String) throws -> JournalChantier?
    func listerJournaux(projetID: UUID) throws -> [JournalChantier]
    func listerPresences(journalID: UUID) throws -> [Presence]
    @discardableResult
    func enregistrerJournal(
        id: UUID?,
        projetID: UUID,
        jour: String,
        brouillon: JournalBrouillon
    ) throws -> JournalChantier
    func signerJournal(id: UUID, reference: String) throws
}

@MainActor
protocol DeficienceRepository {
    func listerDeficiences(projetID: UUID) throws -> [Deficience]
    @discardableResult
    func creerDeficience(projetID: UUID, brouillon: DeficienceBrouillon) throws -> Deficience
    func transitionDeficience(id: UUID, vers: StatutDeficience) throws
    func supprimerDeficience(id: UUID) throws
}

@MainActor
final class SwiftDataChantierRepository: ProjetRepository, EntrepriseRepository, JournalRepository,
    DeficienceRepository
{
    private let context: ModelContext
    private let fichiers: FichiersChantier
    init(context: ModelContext, fichiers: FichiersChantier) {
        self.context = context
        self.fichiers = fichiers
    }

    func listerProjets() throws -> [Projet] {
        let projets = try context.fetch(FetchDescriptor<Projet>())
        return projets.sorted { premierProjet, secondProjet in
            premierProjet.nom.localizedStandardCompare(secondProjet.nom) == .orderedAscending
        }
    }

    func projet(id: UUID) throws -> Projet? {
        // SwiftData filtre par identifiant dans le magasin avant de renvoyer le modèle.
        let requete = FetchDescriptor<Projet>(predicate: #Predicate { projet in projet.id == id })
        let projets = try context.fetch(requete)
        return projets.first
    }

    @discardableResult
    func enregistrerProjet(id: UUID?, brouillon: ProjetBrouillon) throws -> Projet {
        try validerTexte(brouillon.numero, champ: "numéro")
        try validerTexte(brouillon.nom, champ: "nom")
        try validerTexte(brouillon.client, champ: "client")
        try validerTexte(brouillon.adresse, champ: "adresse")
        guard TimeZone(identifier: brouillon.timeZoneIdentifier) != nil else {
            throw ChantierErreur.champInvalide("fuseau horaire")
        }
        if let position = brouillon.position {
            guard (-90...90).contains(position.latitude), (-180...180).contains(position.longitude) else {
                throw ChantierErreur.champInvalide("coordonnées")
            }
        }
        // Un seuil de pluie négatif ou des bornes de température inversées fausseraient le bilan.
        guard brouillon.seuilPluieMM.isFinite, brouillon.seuilPluieMM >= 0,
            brouillon.seuilFroidC.isFinite, brouillon.seuilChaleurC.isFinite,
            brouillon.seuilFroidC <= brouillon.seuilChaleurC
        else {
            throw ChantierErreur.champInvalide("seuils météo")
        }
        let modele: Projet
        if let id {
            guard let existant = try projet(id: id) else {
                throw ChantierErreur.introuvable
            }
            modele = existant
            modele.appliquer(brouillon, autorisation: MutationChantier())
        } else {
            modele = Projet(brouillon: brouillon)
            context.insert(modele)
        }
        try sauvegarder()
        return modele
    }

    func listerEntreprises() throws -> [Entreprise] {
        let entreprises = try context.fetch(FetchDescriptor<Entreprise>())
        return entreprises.sorted { premiereEntreprise, secondeEntreprise in
            premiereEntreprise.nom.localizedStandardCompare(secondeEntreprise.nom) == .orderedAscending
        }
    }

    private func entreprise(id: UUID) throws -> Entreprise? {
        let requete = FetchDescriptor<Entreprise>(predicate: #Predicate { entreprise in entreprise.id == id })
        let entreprises = try context.fetch(requete)
        return entreprises.first
    }

    @discardableResult
    func enregistrerEntreprise(id: UUID?, brouillon: EntrepriseBrouillon) throws -> Entreprise {
        try validerTexte(brouillon.nom, champ: "nom")
        try validerTexte(brouillon.corpsMetier, champ: "corps de métier")
        try validerTexte(brouillon.contact, champ: "contact")
        let modele: Entreprise
        if let id {
            guard let existant = try entreprise(id: id) else {
                throw ChantierErreur.introuvable
            }
            modele = existant
            modele.appliquer(brouillon, autorisation: MutationChantier())
        } else {
            modele = Entreprise(brouillon: brouillon)
            context.insert(modele)
        }
        try sauvegarder()
        return modele
    }

    // Un échec annule les mutations en attente dans le contexte, y compris les insertions et suppressions.
    private func sauvegarder() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func validerTexte(_ valeur: String, champ: String) throws {
        guard !valeur.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ChantierErreur.champInvalide(champ)
        }
    }

    func journal(projetID: UUID, jour: String) throws -> JournalChantier? {
        let cle = "\(projetID.uuidString):\(jour)"
        let requete = FetchDescriptor<JournalChantier>(
            predicate: #Predicate { journal in journal.cleProjetJour == cle }
        )
        let journaux = try context.fetch(requete)
        return journaux.first
    }

    func listerJournaux(projetID: UUID) throws -> [JournalChantier] {
        try context.fetch(
            FetchDescriptor<JournalChantier>(
                predicate: #Predicate { $0.projetID == projetID },
                sortBy: [SortDescriptor(\.jour, order: .reverse)]
            )
        )
    }

    func listerPresences(journalID: UUID) throws -> [Presence] {
        try context.fetch(FetchDescriptor<Presence>(predicate: #Predicate { $0.journalID == journalID }))
    }

    @discardableResult
    func enregistrerJournal(
        id: UUID?,
        projetID: UUID,
        jour: String,
        brouillon: JournalBrouillon
    ) throws -> JournalChantier {
        guard try projet(id: projetID) != nil else {
            throw ChantierErreur.introuvable
        }
        guard jourValide(jour) else {
            throw ChantierErreur.champInvalide("jour")
        }

        // Un journal contient au plus un effectif par entreprise du répertoire.
        var entreprisesDejaAjoutees = Set<UUID>()
        for presence in brouillon.presences {
            guard presence.effectif >= 0, entreprisesDejaAjoutees.insert(presence.entrepriseID).inserted,
                try entreprise(id: presence.entrepriseID) != nil
            else {
                throw ChantierErreur.champInvalide("présences")
            }
        }

        // Les valeurs météo sont facultatives. Lorsqu’il y en a, elles doivent être exploitables.
        if let meteo = brouillon.meteo {
            if let temperature = meteo.temperature, !temperature.isFinite {
                throw ChantierErreur.champInvalide("météo")
            }
            if let precipitations = meteo.precipitations {
                guard precipitations.isFinite, precipitations >= 0 else {
                    throw ChantierErreur.champInvalide("météo")
                }
            }
        }

        // Vérifier le journal déjà associé au jour avant de modifier le journal ou ses présences.
        let existant = try journal(projetID: projetID, jour: jour)
        if existant?.signatureReference != nil {
            throw ChantierErreur.journalSigne
        }
        if let id {
            guard existant?.id == id else {
                throw ChantierErreur.introuvable
            }
        } else if existant != nil {
            throw ChantierErreur.journalDejaExistant
        }

        let anciennesPresences: [Presence]
        let modele: JournalChantier
        if let existant {
            anciennesPresences = try listerPresences(journalID: existant.id)
            modele = existant
            try modele.appliquer(brouillon, autorisation: MutationChantier())
        } else {
            anciennesPresences = []
            modele = JournalChantier(projetID: projetID, jour: jour, brouillon: brouillon)
            context.insert(modele)
        }

        // Le remplacement complet des présences est sauvegardé avec le journal.
        for presence in anciennesPresences {
            context.delete(presence)
        }
        for presence in brouillon.presences {
            let nouvellePresence = Presence(
                journalID: modele.id,
                entrepriseID: presence.entrepriseID,
                effectif: presence.effectif
            )
            context.insert(nouvellePresence)
        }

        try sauvegarder()
        return modele
    }

    func signerJournal(id: UUID, reference: String) throws {
        let requete = FetchDescriptor<JournalChantier>(predicate: #Predicate { journal in journal.id == id })
        let journaux = try context.fetch(requete)
        guard let modele = journaux.first else {
            throw ChantierErreur.introuvable
        }
        guard modele.signatureReference == nil else {
            throw ChantierErreur.journalSigne
        }
        guard fichiers.existe(reference) else {
            throw ChantierErreur.champInvalide("signature")
        }
        try modele.signer(reference: reference, autorisation: MutationChantier())
        try sauvegarder()
    }

    func listerDeficiences(projetID: UUID) throws -> [Deficience] {
        try context.fetch(
            FetchDescriptor<Deficience>(
                predicate: #Predicate { $0.projetID == projetID },
                sortBy: [SortDescriptor(\.numero)]
            )
        )
    }

    @discardableResult
    func creerDeficience(projetID: UUID, brouillon: DeficienceBrouillon) throws -> Deficience {
        guard let projet = try projet(id: projetID) else {
            throw ChantierErreur.introuvable
        }
        guard try entreprise(id: brouillon.entrepriseID) != nil else {
            throw ChantierErreur.introuvable
        }
        try validerTexte(brouillon.titre, champ: "titre")
        try validerTexte(brouillon.details, champ: "description")
        guard !brouillon.photoReferences.isEmpty,
            brouillon.photoReferences.allSatisfy({ fichiers.existe($0) })
        else {
            throw ChantierErreur.champInvalide("photos")
        }
        guard (-90...90).contains(brouillon.position.latitude),
            (-180...180).contains(brouillon.position.longitude)
        else {
            throw ChantierErreur.champInvalide("coordonnées")
        }

        // Avancer le compteur et insérer la fiche dans la même sauvegarde pour éviter les doublons.
        let numero = try projet.attribuerNumero(autorisation: MutationChantier())
        let modele = Deficience(projetID: projetID, numero: numero, brouillon: brouillon)
        context.insert(modele)
        for reference in brouillon.photoReferences {
            let photo = PhotoDeficience(cheminFichier: reference)
            context.insert(photo)
            modele.joindre(photo, autorisation: MutationChantier())
        }
        try sauvegarder()
        return modele
    }

    func transitionDeficience(id: UUID, vers: StatutDeficience) throws {
        let requete = FetchDescriptor<Deficience>(
            predicate: #Predicate { deficience in deficience.id == id }
        )
        let deficiences = try context.fetch(requete)
        guard let modele = deficiences.first else {
            throw ChantierErreur.introuvable
        }
        try modele.avancer(vers: vers, autorisation: MutationChantier())
        try sauvegarder()
    }

    func supprimerDeficience(id: UUID) throws {
        let fiches = try context.fetch(FetchDescriptor<Deficience>())
        guard let fiche = fiches.first(where: { $0.id == id }) else {
            throw ChantierErreur.introuvable
        }

        // Une autre fiche peut encore utiliser le même fichier.
        var referencesConservees = Set<String>()
        for autreFiche in fiches where autreFiche.id != id {
            referencesConservees.formUnion(autreFiche.photoReferences)
        }
        let fichiersASupprimer = fiche.photoReferences.filter { reference in
            !referencesConservees.contains(reference)
        }

        context.delete(fiche)
        try sauvegarder()

        // Attendre la sauvegarde avant d’effacer des fichiers que SwiftData ne peut pas restaurer.
        for reference in fichiersASupprimer {
            fichiers.supprimer(reference)
        }
    }

    private func jourValide(_ jour: String) -> Bool {
        // La clé civile est déjà normalisée. UTC sert ici à vérifier sa forme indépendamment du fuseau.
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = TimeZone(secondsFromGMT: 0)!
        format.dateFormat = "yyyy-MM-dd"
        format.isLenient = false
        guard let date = format.date(from: jour) else {
            return false
        }
        return format.string(from: date) == jour
    }
}
