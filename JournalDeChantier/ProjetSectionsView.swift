import Observation
import ImageIO
import PencilKit
import SwiftUI
import UIKit

struct ProjetSectionsView: View {
    private enum Sortie { case jour(Date), section(SectionProjet), retour, modifierProjet }

    let projet: Projet
    let dependances: DependancesChantier
    @Binding var modification: Bool
    @Environment(\.dismiss) private var fermer
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    @State private var section: SectionProjet
    @State private var journal: JournalViewModel
    @State private var sortieEnAttente: Sortie?
    @State private var confirmerSortie = false

    init(projet: Projet, section: SectionProjet, modification: Binding<Bool>, dependances: DependancesChantier) {
        self.projet = projet
        self.dependances = dependances
        _modification = modification
        _section = State(initialValue: section)
        _journal = State(initialValue: JournalViewModel(
            projet: projet, journaux: dependances.repository, entreprises: dependances.repository,
            meteoService: dependances.meteo, fichiers: dependances.fichiers, date: dependances.maintenant
        ))
    }

    var body: some View {
        ZStack {
            contenu
                .id(section)
                .transition(.opacity)
        }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Picker("Section", selection: Binding(get: { section }, set: { demander(.section($0)) })) {
                    Text("Aperçu").tag(SectionProjet.apercu)
                    Text("Journal").tag(SectionProjet.journal)
                    Text("Déficiences").tag(SectionProjet.deficiences)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("projectSectionPicker")
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
            .navigationBarBackButtonHidden(section == .journal && journal.aDesModifications)
            .toolbar {
                if section == .journal && journal.aDesModifications {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Projets", systemImage: "chevron.left") { demander(.retour) }
                            .accessibilityIdentifier("leaveProjectButton")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Modifier le projet", systemImage: "pencil") { demander(.modifierProjet) }
                        .accessibilityIdentifier("editProjectButton")
                }
            }
            .confirmationDialog("Modifications non enregistrées", isPresented: $confirmerSortie, titleVisibility: .visible) {
                Button("Enregistrer et continuer") { resoudre(.enregistrer) }
                Button("Abandonner les modifications", role: .destructive) { resoudre(.abandonner) }
                Button("Annuler", role: .cancel) { resoudre(.annuler) }
            }
            .onChange(of: modification) { _, ouverte in
                if !ouverte && section == .journal && !journal.charge {
                    Task { await journal.charger() }
                }
            }
    }

    @ViewBuilder private var contenu: some View {
        switch section {
        case .apercu:
            TableauProjetView(
                projet: projet, journaux: dependances.repository, deficiences: dependances.repository,
                entreprises: dependances.repository, fichiers: dependances.fichiers, dateFixe: dependances.jourFixe,
                ouvrirJournal: { demander(.section(.journal)) }, ouvrirDeficiences: { demander(.section(.deficiences)) }
            )
        case .journal:
            JournalProjetView(modele: journal, demanderDate: { demander(.jour($0)) })
        case .deficiences:
            DeficiencesProjetView(projet: projet, deficiences: dependances.repository,
                                  entreprises: dependances.repository, fichiers: dependances.fichiers,
                                  maintenant: dependances.maintenant, modeDemo: dependances.modeDemo)
        }
    }

    private func demander(_ sortie: Sortie) {
        if case .section(let cible) = sortie, cible == section { return }
        if case .jour(let date) = sortie, JourChantier.cle(pour: date, fuseau: projet.timeZoneIdentifier) == journal.jour { return }
        if section == .journal && journal.aDesModifications {
            sortieEnAttente = sortie
            confirmerSortie = true
        } else {
            executer(sortie)
        }
    }

    private func resoudre(_ choix: JournalViewModel.ChoixSortie) {
        defer { sortieEnAttente = nil }
        guard let sortieEnAttente, journal.autoriserSortie(choix) else { return }
        executer(sortieEnAttente)
    }

    private func executer(_ sortie: Sortie) {
        switch sortie {
        case .jour(let date):
            journal.changerDate(date)
        case .section(let cible):
            if section == .journal { journal.quitterEdition() }
            withAnimation(mouvementReduit ? .easeOut(duration: 0.12) : .smooth(duration: 0.28)) {
                section = cible
            }
        case .retour:
            journal.quitterEdition()
            fermer()
        case .modifierProjet:
            if section == .journal {
                journal.quitterEdition()
            }
            modification = true
        }
    }
}

struct IndicateursChantier {
    let ouvertes: Int
    let enRetard: Int
    let intemperies: Int
    let journalDuJour: JournalChantier?

    var etatJournal: String {
        guard let journalDuJour else { return "À créer" }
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

    func preparerRapport(projet: Projet, journaux: any JournalRepository, entreprises: any EntrepriseRepository,
                        fichiers: FichiersChantier, quotidien: Bool) {
        urlRapport = nil
        erreur = nil
        do {
            let societes = Dictionary(uniqueKeysWithValues: try entreprises.listerEntreprises().map { ($0.id, $0) })
            let service = RapportPDFService()
            let sousTitre = "\(projet.numero) · \(projet.nom)\nClient : \(projet.client)\nAdresse : \(projet.adresse)"
            if quotidien {
                guard let journal = listeJournaux.first(where: { $0.id == journalID }) else { return }
                let presences = try journaux.listerPresences(journalID: journal.id)
                var lignes = [
                    "Date : \(journal.jour)", "État : \(journal.signatureReference == nil ? "Brouillon" : "Signé")",
                    "Météo : \(journal.meteo?.conditions ?? "Non renseignée")",
                ]
                if let temperature = journal.meteo?.temperature { lignes.append("Température : \(temperature) °C") }
                if let pluie = journal.meteo?.precipitations { lignes.append("Précipitations : \(pluie) mm") }
                lignes += ["", "Effectifs — \(presences.reduce(0) { $0 + $1.effectif }) au total"]
                lignes += presences.map {
                    let entreprise = societes[$0.entrepriseID]
                    let nom = entreprise.map { "\($0.nom) (\($0.corpsMetier))" } ?? "Entreprise"
                    return "\(nom) : \($0.effectif)"
                }
                if presences.isEmpty { lignes.append("Aucune présence enregistrée.") }
                lignes += ["", "Travaux réalisés", journal.travaux]
                var blocs = lignes.map(RapportPDFService.Bloc.texte)
                if let reference = journal.signatureReference {
                    if let date = journal.signeLe {
                        blocs.append(.texte("Signé le \(JourChantier.cle(pour: date, fuseau: projet.timeZoneIdentifier))"))
                    }
                    if fichiers.existe(reference),
                       let donnees = try? Data(contentsOf: fichiers.url(reference)),
                       let dessin = try? PKDrawing(data: donnees), !dessin.bounds.isEmpty {
                        let echelle = min(2, 950 / max(dessin.bounds.width, dessin.bounds.height))
                        blocs.append(.image(dessin.image(from: dessin.bounds.insetBy(dx: -3, dy: -3), scale: echelle), legende: "Signature du journal"))
                    } else {
                        blocs.append(.texte("Le fichier de signature est indisponible."))
                    }
                }
                urlRapport = try service.produire(titre: "Journal quotidien", sousTitre: sousTitre, blocs: blocs)
            } else {
                let blocs = listeDeficiences.flatMap { deficience -> [RapportPDFService.Bloc] in
                    let echeance = JourChantier.cle(pour: deficience.echeance, fuseau: projet.timeZoneIdentifier)
                    var blocs = [
                        "\(deficience.numeroAffiche) · \(deficience.titre)",
                        "\(deficience.gravite.rawValue.capitalized) · \(deficience.statut.libelle) · Échéance \(echeance)",
                        "Responsable : \(societes[deficience.entrepriseID]?.nom ?? "Entreprise")",
                        "Position : \(deficience.latitude), \(deficience.longitude) · \(deficience.photoReferences.count) photo(s)",
                        deficience.details
                    ].map(RapportPDFService.Bloc.texte)
                    for (index, reference) in deficience.photoReferences.enumerated() {
                        let legende = "\(deficience.numeroAffiche) · Photo \(index + 1)"
                        if fichiers.existe(reference), let image = photo(url: fichiers.url(reference)) {
                            blocs.append(.image(image, legende: legende))
                        } else {
                            blocs.append(.texte("\(legende) indisponible"))
                        }
                    }
                    return blocs + [.texte("")]
                }
                urlRapport = try service.produire(titre: "Déficiences du projet", sousTitre: sousTitre,
                                                 blocs: blocs.isEmpty ? [.texte("Aucune déficience enregistrée.")] : blocs)
            }
        } catch {
            erreur = error.localizedDescription
        }
    }

    private func photo(url: URL) -> UIImage? {
        let options: [String: Any] = [kCGImageSourceCreateThumbnailFromImageAlways as String: true,
                                      kCGImageSourceCreateThumbnailWithTransform as String: true,
                                      kCGImageSourceThumbnailMaxPixelSize as String: 1100]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}

private struct TableauProjetView: View {
    let projet: Projet
    let journaux: any JournalRepository
    let deficiences: any DeficienceRepository
    let entreprises: any EntrepriseRepository
    let fichiers: FichiersChantier
    let dateFixe: Date?
    let ouvrirJournal: () -> Void
    let ouvrirDeficiences: () -> Void
    @State private var modele = TableauProjetViewModel()
    @State private var rapportOuvert = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var modele = modele
        TimelineView(.everyMinute) { contexte in
            let indicateurs = IndicateursChantier(projet: projet, journaux: modele.listeJournaux,
                                                 deficiences: modele.listeDeficiences, date: dateFixe ?? contexte.date)
            ApercuProjetView(projet: projet, ouvertes: indicateurs.ouvertes, enRetard: indicateurs.enRetard,
                            intemperies: indicateurs.intemperies, etatJournal: indicateurs.etatJournal,
                            ouvrirJournal: ouvrirJournal, ouvrirDeficiences: ouvrirDeficiences,
                            ouvrirRapport: {
                                modele.urlRapport = nil
                                modele.journalID = indicateurs.journalDuJour?.id ?? modele.listeJournaux.first?.id
                                rapportOuvert = true
                            })
        }
        .onAppear(perform: actualiser)
        .onChange(of: scenePhase) { _, phase in if phase == .active { actualiser() } }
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
                        modele.preparerRapport(projet: projet, journaux: journaux, entreprises: entreprises,
                                               fichiers: fichiers, quotidien: true)
                    }
                    .disabled(modele.journalID == nil)
                    Button("Préparer la liste des déficiences PDF") {
                        modele.preparerRapport(projet: projet, journaux: journaux, entreprises: entreprises,
                                               fichiers: fichiers, quotidien: false)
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

    private func actualiser() {
        modele.actualiser(projet: projet, journaux: journaux, deficiences: deficiences)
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
