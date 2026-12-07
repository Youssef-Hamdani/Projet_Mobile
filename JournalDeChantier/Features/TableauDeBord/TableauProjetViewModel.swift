import Foundation
import Observation

struct IndicateursChantier {
    let ouvertes: Int
    let enRetard: Int
    let intemperies: Int
    let journalDuJour: JournalChantier?

    var etatJournal: String {
        guard let journalDuJour else {
            return "À créer"
        }
        return journalDuJour.signatureReference == nil ? "Brouillon" : "Signé"
    }

    init(projet: Projet, journaux: [JournalChantier], deficiences: [Deficience], date: Date) {
        let jour = JourChantier.cle(pour: date, fuseau: projet.timeZoneIdentifier)
        journalDuJour = journaux.first { $0.jour == jour }
        ouvertes = deficiences.filter { $0.statut == .ouverte }.count
        enRetard = deficiences.filter { $0.estEnRetard(a: date, fuseau: projet.timeZoneIdentifier) }.count
        intemperies = journaux.filter { $0.meteo?.estIntemperie(pour: projet) == true }.count
    }
}

@MainActor
@Observable
final class TableauProjetViewModel {
    var erreur: String?
    var urlRapport: URL?
    var journalID: UUID?
    private(set) var listeJournaux: [JournalChantier] = []
    private(set) var listeDeficiences: [Deficience] = []

    func actualiser(projet: Projet, journaux: any JournalRepository, deficiences: any DeficienceRepository) {
        do {
            let journauxLocaux = try journaux.listerJournaux(projetID: projet.id)
            let deficiencesLocales = try deficiences.listerDeficiences(projetID: projet.id)
            listeJournaux = journauxLocaux
            listeDeficiences = deficiencesLocales
            erreur = nil
        } catch {
            erreur = error.localizedDescription
        }
    }
}
