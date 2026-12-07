import Observation
import SwiftUI

struct ProjetSectionsView: View {
    let projet: Projet
    @Binding var section: SectionProjet
    let dependances: DependancesChantier

    var body: some View {
        switch section {
        case .apercu:
            TableauProjetView(
                projet: projet, journaux: dependances.repository, deficiences: dependances.repository,
                entreprises: dependances.repository, maintenant: dependances.maintenant,
                ouvrirJournal: { section = .journal }, ouvrirDeficiences: { section = .deficiences }
            )
        case .journal:
            JournalProjetView(modele: JournalViewModel(
                projet: projet, journaux: dependances.repository, entreprises: dependances.repository,
                meteoService: dependances.meteo, fichiers: dependances.fichiers, date: dependances.maintenant
            ))
        case .deficiences:
            DeficiencesProjetView(projet: projet, deficiences: dependances.repository,
                                  entreprises: dependances.repository, fichiers: dependances.fichiers,
                                  maintenant: dependances.maintenant, modeDemo: dependances.modeDemo)
        }
    }
}

@MainActor
@Observable
private final class TableauProjetViewModel {
    var ouvertes = 0
    var enRetard = 0
    var intemperies = 0
    var etat = "À créer"
    var erreur: String?
    var urlRapport: URL?
    var journalID: UUID?
    private(set) var listeJournaux: [JournalChantier] = []
    private(set) var listeDeficiences: [Deficience] = []

    func actualiser(projet: Projet, journaux: any JournalRepository, deficiences: any DeficienceRepository, maintenant: Date) {
        do {
            listeJournaux = try journaux.listerJournaux(projetID: projet.id)
            listeDeficiences = try deficiences.listerDeficiences(projetID: projet.id)
            let jour = JourChantier.cle(pour: maintenant, fuseau: projet.timeZoneIdentifier)
            let journal = listeJournaux.first { $0.jour == jour }
            journalID = journal?.id ?? listeJournaux.first?.id
            if let journal { etat = journal.signatureReference == nil ? "Brouillon" : "Signé" } else { etat = "À créer" }
            ouvertes = listeDeficiences.filter { $0.statut == .ouverte }.count
            enRetard = listeDeficiences.filter { $0.estEnRetard(a: maintenant, fuseau: projet.timeZoneIdentifier) }.count
            intemperies = listeJournaux.filter { $0.meteo?.estIntemperie(pour: projet) == true }.count
        } catch {
            erreur = error.localizedDescription
        }
    }

    func preparerRapport(projet: Projet, journaux: any JournalRepository, entreprises: any EntrepriseRepository, quotidien: Bool) {
        do {
            let noms = Dictionary(uniqueKeysWithValues: try entreprises.listerEntreprises().map { ($0.id, $0.nom) })
            let service = RapportPDFService()
            let sousTitre = "\(projet.numero) · \(projet.nom) · \(projet.client)"
            if quotidien {
                guard let journal = listeJournaux.first(where: { $0.id == journalID }) else { return }
                let presences = try journaux.listerPresences(journalID: journal.id)
                var lignes = [
                    "Date : \(journal.jour)", "État : \(journal.signatureReference == nil ? "Brouillon" : "Signé")",
                    "Météo : \(journal.meteo?.description ?? "Non renseignée")",
                ]
                if let temperature = journal.meteo?.temperature { lignes.append("Température : \(temperature) °C") }
                if let pluie = journal.meteo?.precipitations { lignes.append("Précipitations : \(pluie) mm") }
                lignes += ["", "Effectifs"] + presences.map { "\(noms[$0.entrepriseID] ?? "Entreprise") : \($0.effectif)" }
                lignes += ["", "Travaux réalisés", journal.travaux]
                urlRapport = try service.produire(titre: "Journal quotidien", sousTitre: sousTitre, lignes: lignes)
            } else {
                let lignes = listeDeficiences.flatMap { deficience in
                    let echeance = JourChantier.cle(pour: deficience.echeance, fuseau: projet.timeZoneIdentifier)
                    return [
                        "\(deficience.numeroAffiche) · \(deficience.titre)",
                        "\(deficience.gravite.rawValue.capitalized) · \(deficience.statut.libelle) · Échéance \(echeance)",
                        "Responsable : \(noms[deficience.entrepriseID] ?? "Entreprise")",
                        "Position : \(deficience.latitude), \(deficience.longitude) · \(deficience.photoReferences.count) photo(s)",
                        deficience.details, ""
                    ]
                }
                urlRapport = try service.produire(titre: "Déficiences du projet", sousTitre: sousTitre,
                                                 lignes: lignes.isEmpty ? ["Aucune déficience enregistrée."] : lignes)
            }
        } catch {
            erreur = error.localizedDescription
        }
    }
}

private struct TableauProjetView: View {
    let projet: Projet
    let journaux: any JournalRepository
    let deficiences: any DeficienceRepository
    let entreprises: any EntrepriseRepository
    let maintenant: Date
    let ouvrirJournal: () -> Void
    let ouvrirDeficiences: () -> Void
    @State private var modele = TableauProjetViewModel()
    @State private var rapportOuvert = false

    var body: some View {
        @Bindable var modele = modele
        ApercuProjetView(projet: projet, ouvertes: modele.ouvertes, enRetard: modele.enRetard,
                        intemperies: modele.intemperies, etatJournal: modele.etat,
                        ouvrirJournal: ouvrirJournal, ouvrirDeficiences: ouvrirDeficiences,
                        ouvrirRapport: {
                            modele.urlRapport = nil
                            rapportOuvert = true
                        })
        .onAppear { modele.actualiser(projet: projet, journaux: journaux, deficiences: deficiences, maintenant: maintenant) }
        .sheet(isPresented: $rapportOuvert) {
            NavigationStack {
                Form {
                    Picker("Journal", selection: $modele.journalID) {
                        if modele.listeJournaux.isEmpty { Text("Aucun").tag(UUID?.none) }
                        ForEach(modele.listeJournaux, id: \.id) { journal in
                            Text(journal.jour).tag(Optional(journal.id))
                        }
                    }
                    Button("Préparer le journal PDF") {
                        modele.preparerRapport(projet: projet, journaux: journaux, entreprises: entreprises, quotidien: true)
                    }
                    .disabled(modele.journalID == nil)
                    Button("Préparer la liste des déficiences PDF") {
                        modele.preparerRapport(projet: projet, journaux: journaux, entreprises: entreprises, quotidien: false)
                    }
                    if let url = modele.urlRapport {
                        ShareLink(item: url) { Label("Partager le PDF", systemImage: "square.and.arrow.up") }
                    }
                    if let erreur = modele.erreur { Text(erreur).foregroundStyle(.red) }
                }
                .navigationTitle("Rapports PDF")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Fermer") { rapportOuvert = false } }
                }
            }
        }
        .alert("Chargement impossible", isPresented: Binding(
            get: { modele.erreur != nil && !rapportOuvert },
            set: { if !$0 { modele.erreur = nil } }
        )) { Button("OK", role: .cancel) { modele.erreur = nil } } message: { Text(modele.erreur ?? "") }
    }
}

extension StatutDeficience {
    var libelle: String {
        switch self {
        case .ouverte: "Ouverte"
        case .corrigee: "Corrigée"
        case .verifiee: "Vérifiée"
        }
    }
}
