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
    var temperature = "" { didSet { if oldValue != temperature { invaliderMeteo() } } }
    var precipitations = "" { didSet { if oldValue != precipitations { invaliderMeteo() } } }
    var conditions = "" { didSet { if oldValue != conditions { invaliderMeteo() } } }
    var entrepriseID: UUID?
    var effectif = 1
    private(set) var entreprises: [Entreprise] = []
    private(set) var presences: [PresenceBrouillon] = []
    private(set) var journal: JournalChantier?
    private(set) var charge = false
    private(set) var rechercheMeteo = false
    enum EtatMeteo { case repos, actualisee, indisponible }
    private(set) var etatMeteo = EtatMeteo.repos
    private var rechercheID = UUID()
    private var meteoOriginale: MeteoSaisie?
    private struct EtatEdition: Equatable {
        let travaux: String
        var meteo: [String]
        let presences: [PresenceBrouillon]
    }
    private var reference: EtatEdition?
    var erreur: String?
    var confirmation: String?

    init(projet: Projet, journaux: any JournalRepository, entreprises: any EntrepriseRepository,
         meteoService: any MeteoService, fichiers: FichiersChantier, date: Date) {
        self.projet = projet
        self.journaux = journaux
        entreprisesRepository = entreprises
        self.meteoService = meteoService
        self.fichiers = fichiers
        self.date = date
    }

    var jour: String { JourChantier.cle(pour: date, fuseau: projet.timeZoneIdentifier) }
    var verrouille: Bool { journal?.signatureReference != nil }
    private var champsMeteo: [String] { [temperature, precipitations, conditions] }
    private var edition: EtatEdition { EtatEdition(travaux: travaux, meteo: champsMeteo, presences: presences) }
    var aDesModifications: Bool { charge && !verrouille && reference != edition }
    var meteoManuelleProtegee: Bool {
        let origine = meteoOriginale
        return origine?.source == .manuelle || origine?.modifieeManuellement == true ||
            [origine?.temperature.map { String($0) } ?? "",
             origine?.precipitations.map { String($0) } ?? "", origine?.conditions ?? ""] != champsMeteo
    }

    enum ChoixSortie { case enregistrer, abandonner, annuler }

    func autoriserSortie(_ choix: ChoixSortie) -> Bool {
        switch choix {
        case .enregistrer: return enregistrer()
        case .abandonner: return true
        case .annuler: return false
        }
    }

    func changerDate(_ nouvelleDate: Date) {
        guard JourChantier.cle(pour: nouvelleDate, fuseau: projet.timeZoneIdentifier) != jour else { return }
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
                presences = try journaux.listerPresences(journalID: journal.id).map {
                    PresenceBrouillon(entrepriseID: $0.entrepriseID, effectif: $0.effectif)
                }
            } else {
                presences = []
            }
            entrepriseID = nil
            effectif = 1
            appliquer(journal?.meteo)
            reference = edition
            charge = true
            if journal == nil { await recupererMeteo(preremplissage: true) }
        } catch {
            erreur = error.localizedDescription
        }
    }

    func recupererMeteo(remplacerManuelle: Bool = false, preremplissage: Bool = false) async {
        guard charge, !verrouille, !rechercheMeteo,
              remplacerManuelle || !meteoManuelleProtegee,
              let position = projet.position else { return }
        let jourDemande = jour
        let fuseau = projet.timeZoneIdentifier
        let id = UUID()
        rechercheID = id
        rechercheMeteo = true
        defer { if rechercheID == id { rechercheMeteo = false } }
        do {
            let meteo = try await meteoService.obtenir(position: position, jour: jourDemande, fuseau: fuseau)
            guard !Task.isCancelled, rechercheID == id, charge, !verrouille,
                  jour == jourDemande, projet.timeZoneIdentifier == fuseau, projet.position == position else { return }
            appliquer(meteo)
            if preremplissage { reference?.meteo = champsMeteo }
            etatMeteo = .actualisee
        } catch {
            guard !Task.isCancelled, rechercheID == id, jour == jourDemande else { return }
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
        guard let entrepriseID, !verrouille else { return }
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
        guard charge, !verrouille else { return false }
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
        guard !verrouille, let journal, !dessin.strokes.isEmpty else { return false }
        guard enregistrer() else { return false }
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
        let temperature = try lireNombre(temperature, champ: "température")
        let precipitations = try lireNombre(precipitations, champ: "précipitations")
        let texte = conditions.trimmingCharacters(in: .whitespacesAndNewlines)
        guard temperature != nil || precipitations != nil || !texte.isEmpty else { return nil }
        let conditions = texte.isEmpty ? nil : texte
        if let original = meteoOriginale,
           original.temperature == temperature, original.precipitations == precipitations,
           original.conditions == conditions {
            return original
        }
        return MeteoSaisie(temperature: temperature, precipitations: precipitations, conditions: conditions,
                          source: .manuelle, modifieeManuellement: true)
    }

    private func lireNombre(_ saisie: String, champ: String) throws -> Double? {
        let valeur = saisie.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !valeur.isEmpty else { return nil }
        guard let nombre = Double(valeur), nombre.isFinite else { throw ChantierErreur.champInvalide(champ) }
        return nombre
    }
}
