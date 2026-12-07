import Foundation
import Observation
import PencilKit

@MainActor
@Observable
final class JournalViewModel {
    let projet: Projet
    let journaux: any JournalRepository
    let entreprisesRepository: any EntrepriseRepository
    let meteoService: any MeteoService
    let fichiers: FichiersChantier
    private(set) var date: Date
    var travaux = ""
    // Une retouche rend caduque la suggestion météo calculée avec l’état précédent du formulaire.
    var temperature = "" {
        didSet {
            if oldValue != temperature {
                invaliderMeteo()
            }
        }
    }
    var precipitations = "" {
        didSet {
            if oldValue != precipitations {
                invaliderMeteo()
            }
        }
    }
    var conditions = "" {
        didSet {
            if oldValue != conditions {
                invaliderMeteo()
            }
        }
    }
    var entrepriseID: UUID?
    var effectif = 1
    private(set) var entreprises: [Entreprise] = []
    private(set) var presences: [PresenceBrouillon] = []
    private(set) var journal: JournalChantier?
    private(set) var charge = false
    private(set) var rechercheMeteo = false
    enum EtatMeteo {
        case repos, actualisee, indisponible
    }
    private(set) var etatMeteo = EtatMeteo.repos
    private var rechercheID = UUID()
    private var meteoOriginale: MeteoSaisie?
    private struct EtatEdition: Equatable {
        let travaux: String
        var meteo: [String]
        let presences: [PresenceBrouillon]
    }
    // Comparer à l’état chargé ou sauvegardé permet de reconnaître une saisie remise à sa valeur initiale.
    private var reference: EtatEdition?
    var erreur: String?
    var confirmation: String?

    init(
        projet: Projet,
        journaux: any JournalRepository,
        entreprises: any EntrepriseRepository,
        meteoService: any MeteoService,
        fichiers: FichiersChantier,
        date: Date
    ) {
        self.projet = projet
        self.journaux = journaux
        entreprisesRepository = entreprises
        self.meteoService = meteoService
        self.fichiers = fichiers
        self.date = date
    }

    var jour: String {
        JourChantier.cle(pour: date, fuseau: projet.timeZoneIdentifier)
    }
    var verrouille: Bool {
        journal?.signatureReference != nil
    }
    private var champsMeteo: [String] {
        [temperature, precipitations, conditions]
    }
    private var edition: EtatEdition {
        EtatEdition(travaux: travaux, meteo: champsMeteo, presences: presences)
    }
    var aDesModifications: Bool {
        charge && !verrouille && reference != edition
    }
    var meteoManuelleProtegee: Bool {
        let origine = meteoOriginale
        if origine?.source == .manuelle || origine?.modifieeManuellement == true {
            return true
        }

        let temperatureOriginale = origine?.temperature.map { String($0) } ?? ""
        let precipitationsOriginales = origine?.precipitations.map { String($0) } ?? ""
        let conditionsOriginales = origine?.conditions ?? ""
        let champsOriginaux = [temperatureOriginale, precipitationsOriginales, conditionsOriginales]
        return champsOriginaux != champsMeteo
    }

    enum ChoixSortie {
        case enregistrer, abandonner, annuler
    }

    func autoriserSortie(_ choix: ChoixSortie) -> Bool {
        switch choix {
        case .enregistrer:
            return enregistrer()
        case .abandonner:
            return true
        case .annuler:
            return false
        }
    }

    func changerDate(_ nouvelleDate: Date) {
        guard JourChantier.cle(pour: nouvelleDate, fuseau: projet.timeZoneIdentifier) != jour else {
            return
        }
        quitterEdition()
        date = nouvelleDate
    }

    func quitterEdition() {
        invaliderMeteo()
        charge = false
    }

    // Une réponse en vol ne peut plus s’appliquer après un changement de jour, de saisie ou d’édition.
    private func invaliderMeteo() {
        rechercheID = UUID()
        rechercheMeteo = false
        etatMeteo = .repos
    }

    func charger() async {
        charge = false
        invaliderMeteo()
        confirmation = nil
        erreur = nil
        do {
            entreprises = try entreprisesRepository.listerEntreprises()
            journal = try journaux.journal(projetID: projet.id, jour: jour)
            travaux = journal?.travaux ?? ""
            if let journal {
                let presencesEnregistrees = try journaux.listerPresences(journalID: journal.id)
                presences = presencesEnregistrees.map { presence in
                    PresenceBrouillon(entrepriseID: presence.entrepriseID, effectif: presence.effectif)
                }
            } else {
                presences = []
            }
            entrepriseID = nil
            effectif = 1
            appliquer(journal?.meteo)
            reference = edition
            charge = true
            if journal == nil {
                await recupererMeteo(preremplissage: true)
            }
        } catch {
            erreur = error.localizedDescription
        }
    }

    func recupererMeteo(remplacerManuelle: Bool = false, preremplissage: Bool = false) async {
        guard charge, !verrouille, !rechercheMeteo,
            remplacerManuelle || !meteoManuelleProtegee,
            let position = projet.position
        else {
            return
        }

        // Capturer le jour et le fuseau avant la suspension pour vérifier la destination de la réponse.
        let jourDemande = jour
        let fuseau = projet.timeZoneIdentifier
        let identifiantRequete = UUID()
        rechercheID = identifiantRequete
        rechercheMeteo = true
        defer {
            // Une requête périmée ne doit pas masquer la progression d’une recherche plus récente.
            if rechercheID == identifiantRequete {
                rechercheMeteo = false
            }
        }
        do {
            let meteo = try await meteoService.obtenir(position: position, jour: jourDemande, fuseau: fuseau)

            guard !Task.isCancelled, rechercheID == identifiantRequete, charge, !verrouille else {
                return
            }
            guard jour == jourDemande, projet.timeZoneIdentifier == fuseau, projet.position == position else {
                return
            }

            appliquer(meteo)
            if preremplissage {
                // Le préremplissage devient la référence météo. Les travaux et effectifs restent comparés
                // à leur état initial, même s’ils ont été modifiés pendant la requête.
                reference?.meteo = champsMeteo
            }
            etatMeteo = .actualisee
        } catch {
            guard !Task.isCancelled, rechercheID == identifiantRequete, jour == jourDemande else {
                return
            }
            etatMeteo = .indisponible
        }
    }

    private func appliquer(_ meteo: MeteoSaisie?) {
        meteoOriginale = meteo
        temperature = meteo?.temperature.map { String($0) } ?? ""
        precipitations = meteo?.precipitations.map { String($0) } ?? ""
        conditions = meteo?.conditions ?? ""
    }

    func ajouterPresence() {
        guard let entrepriseID, !verrouille else {
            return
        }
        if let index = presences.firstIndex(where: { $0.entrepriseID == entrepriseID }) {
            presences[index].effectif = effectif
        } else {
            presences.append(PresenceBrouillon(entrepriseID: entrepriseID, effectif: effectif))
        }
    }

    func retirerPresence(_ id: UUID) {
        presences.removeAll { $0.entrepriseID == id }
    }

    @discardableResult
    func enregistrer() -> Bool {
        guard charge, !verrouille else {
            return false
        }
        invaliderMeteo()
        do {
            let saisie = try construireMeteo()
            journal = try journaux.enregistrerJournal(
                id: journal?.id,
                projetID: projet.id,
                jour: jour,
                brouillon: JournalBrouillon(travaux: travaux, meteo: saisie, presences: presences)
            )
            meteoOriginale = saisie
            reference = edition
            erreur = nil
            confirmation = "Brouillon enregistré"
            return true
        } catch {
            erreur = error.localizedDescription
            confirmation = nil
            return false
        }
    }

    func signer(_ dessin: PKDrawing) -> Bool {
        guard !verrouille, let journal, !dessin.strokes.isEmpty else {
            return false
        }
        // Sauvegarder la saisie avant de verrouiller le journal avec la signature.
        guard enregistrer() else {
            return false
        }

        do {
            // Le dépôt verrouille le journal après l’écriture du tracé. Nettoyer la pièce si ce verrouillage échoue.
            let reference = try fichiers.conserver(dessin.dataRepresentation(), extensionFichier: "signature")
            do {
                try journaux.signerJournal(id: journal.id, reference: reference)
            } catch {
                fichiers.supprimer(reference)
                throw error
            }
            confirmation = "Journal signé et verrouillé"
            return true
        } catch {
            erreur = error.localizedDescription
            return false
        }
    }

    private func construireMeteo() throws -> MeteoSaisie? {
        let temperatureSaisie = try lireNombre(temperature, champ: "température")
        let precipitationsSaisies = try lireNombre(precipitations, champ: "précipitations")
        let texte = conditions.trimmingCharacters(in: .whitespacesAndNewlines)
        let conditionsSaisies = texte.isEmpty ? nil : texte
        guard temperatureSaisie != nil || precipitationsSaisies != nil || conditionsSaisies != nil else {
            return nil
        }

        // Garder la provenance API si les valeurs météo sont restées identiques.
        if let originale = meteoOriginale,
            originale.temperature == temperatureSaisie,
            originale.precipitations == precipitationsSaisies,
            originale.conditions == conditionsSaisies
        {
            return originale
        }

        return MeteoSaisie(
            temperature: temperatureSaisie,
            precipitations: precipitationsSaisies,
            conditions: conditionsSaisies,
            source: .manuelle,
            modifieeManuellement: true
        )
    }

    private func lireNombre(_ saisie: String, champ: String) throws -> Double? {
        let valeur = saisie.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !valeur.isEmpty else {
            return nil
        }
        guard let nombre = Double(valeur), nombre.isFinite else {
            throw ChantierErreur.champInvalide(champ)
        }
        return nombre
    }
}
