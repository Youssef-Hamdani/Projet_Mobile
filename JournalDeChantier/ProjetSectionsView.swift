import Observation
import ImageIO
import PencilKit
import QuickLook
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
        TabView(selection: Binding(get: { section }, set: { demander(.section($0)) })) {
            contenu(.apercu)
                .tabItem { Label("Aperçu", systemImage: "rectangle.grid.2x2") }
                .tag(SectionProjet.apercu)
            contenu(.journal)
                .tabItem { Label("Journal", systemImage: "book.closed") }
                .tag(SectionProjet.journal)
            contenu(.deficiences)
                .tabItem { Label("Déficiences", systemImage: "checklist") }
                .tag(SectionProjet.deficiences)
        }
            .toolbarBackground(Color(uiColor: .systemGroupedBackground), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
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

    @ViewBuilder private func contenu(_ destination: SectionProjet) -> some View {
        switch destination {
        case .apercu:
            TableauProjetView(
                projet: projet, journaux: dependances.repository, deficiences: dependances.repository,
                entreprises: dependances.repository, fichiers: dependances.fichiers, dateFixe: dependances.jourFixe,
                visible: section == .apercu,
                ouvrirJournal: { demander(.section(.journal)) }, ouvrirDeficiences: { demander(.section(.deficiences)) }
            )
        case .journal:
            JournalProjetView(modele: journal, actif: section == .journal, demanderDate: { demander(.jour($0)) })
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
                guard let journal = listeJournaux.first(where: { $0.id == journalID }) else {
                    erreur = "Choisissez un journal enregistré."
                    return
                }
                let presences = try journaux.listerPresences(journalID: journal.id)
                var blocs: [RapportPDFService.Bloc] = [
                    .rubrique("\(journal.jour) · \(journal.signatureReference == nil ? "Brouillon" : "Signé")"),
                    .rubrique("Conditions météo"),
                ]
                let meteo = journal.meteo
                let donneesMeteo = [
                    meteo?.conditions,
                    meteo?.temperature.map { "Température : \($0) °C" },
                    meteo?.precipitations.map { "Précipitations : \($0) mm" },
                ].compactMap { $0 }
                blocs += donneesMeteo.isEmpty ? [.texte("Aucune donnée météo enregistrée.")] : donneesMeteo.map(RapportPDFService.Bloc.texte)
                blocs.append(.rubrique("Effectifs · \(presences.reduce(0) { $0 + $1.effectif }) au total"))
                blocs += presences.map {
                    let entreprise = societes[$0.entrepriseID]
                    let nom = entreprise.map { "\($0.nom) (\($0.corpsMetier))" } ?? "Entreprise"
                    return .texte("\(nom) : \($0.effectif)")
                }
                if presences.isEmpty { blocs.append(.texte("Aucune présence enregistrée.")) }
                blocs += [.rubrique("Travaux réalisés"), .texte(journal.travaux.isEmpty ? "Aucun travail consigné." : journal.travaux)]
                if let reference = journal.signatureReference {
                    let legende = journal.signeLe.map {
                        "Signature du journal · \(JourChantier.cle(pour: $0, fuseau: projet.timeZoneIdentifier))"
                    } ?? "Signature du journal"
                    if fichiers.existe(reference),
                       let donnees = try? Data(contentsOf: fichiers.url(reference)),
                       let dessin = try? PKDrawing(data: donnees), !dessin.bounds.isEmpty {
                        let echelle = min(2, 950 / max(dessin.bounds.width, dessin.bounds.height))
                        let tracésNoirs = dessin.strokes.map { trace in
                            PKStroke(ink: PKInk(trace.ink.inkType, color: .black),
                                     path: trace.path, transform: trace.transform, mask: trace.mask)
                        }
                        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                            let image = PKDrawing(strokes: tracésNoirs)
                                .image(from: dessin.bounds.insetBy(dx: -3, dy: -3), scale: echelle)
                            blocs.append(.image(image, legende: legende, hauteurMaximale: 90))
                        }
                    } else {
                        blocs.append(.rubrique(legende))
                        blocs.append(.texte("Le fichier de signature est indisponible."))
                    }
                }
                urlRapport = try service.produire(titre: "Journal quotidien", sousTitre: sousTitre, blocs: blocs)
            } else {
                let blocs = listeDeficiences.flatMap { deficience -> [RapportPDFService.Bloc] in
                    let echeance = JourChantier.cle(pour: deficience.echeance, fuseau: projet.timeZoneIdentifier)
                    let photos = deficience.photoReferences
                    var blocs: [RapportPDFService.Bloc] = [
                        .rubrique("\(deficience.numeroAffiche) · \(deficience.titre)"),
                        .texte("\(deficience.gravite.rawValue.capitalized) · \(deficience.statut.libelle) · Échéance \(echeance)"),
                        .texte("Responsable : \(societes[deficience.entrepriseID]?.nom ?? "Entreprise")"),
                        .texte("Position : \(deficience.latitude), \(deficience.longitude) · Photos : \(photos.count)"),
                        .texte(deficience.details),
                    ]
                    for (index, reference) in photos.enumerated() {
                        let legende = "\(deficience.numeroAffiche) · Photo \(index + 1)"
                        if fichiers.existe(reference), let image = photo(url: fichiers.url(reference)) {
                            blocs.append(.image(image, legende: legende))
                        } else {
                            blocs.append(.texte("\(legende) indisponible"))
                        }
                    }
                    return blocs
                }
                let sommaire = "Nombre de déficiences : \(listeDeficiences.count)"
                urlRapport = try service.produire(titre: "Déficiences du projet", sousTitre: sousTitre,
                                                 blocs: [.texte(sommaire)] + blocs)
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
    let visible: Bool
    let ouvrirJournal: () -> Void
    let ouvrirDeficiences: () -> Void
    @State private var modele = TableauProjetViewModel()
    @State private var rapportOuvert = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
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
        .onChange(of: visible) { _, active in if active { actualiser() } }
        .onChange(of: scenePhase) { _, phase in if phase == .active { actualiser() } }
        .sheet(isPresented: $rapportOuvert) {
            RapportsProjetView(modele: modele) { quotidien in
                modele.preparerRapport(projet: projet, journaux: journaux, entreprises: entreprises,
                                       fichiers: fichiers, quotidien: quotidien)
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

private struct RapportsProjetView: View {
    private enum Rapport {
        case journal, deficiences

        var titre: String {
            switch self {
            case .journal: "Préparer le journal PDF"
            case .deficiences: "Préparer les déficiences en PDF"
            }
        }

        var confirmation: String {
            switch self {
            case .journal: "Journal PDF prêt"
            case .deficiences: "Rapport des déficiences prêt"
            }
        }
    }

    @Bindable var modele: TableauProjetViewModel
    let preparer: (Bool) -> Void
    @Environment(\.dismiss) private var fermer
    @State private var preparation: Rapport?
    @State private var rapportPret: Rapport?
    @State private var apercuPDF: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Journal", selection: $modele.journalID) {
                        if modele.listeJournaux.isEmpty { Text("Aucun").tag(UUID?.none) }
                        ForEach(modele.listeJournaux, id: \.id) { journal in
                            Text(journal.jour).tag(Optional(journal.id))
                        }
                    }
                    .disabled(preparation != nil)
                    bouton(.journal, symbole: "doc.text")
                        .buttonStyle(.borderedProminent)
                        .disabled(modele.journalID == nil || preparation != nil)
                        .accessibilityIdentifier("prepareJournalPDFButton")
                }
                Section {
                    bouton(.deficiences, symbole: "checklist")
                        .buttonStyle(.bordered)
                        .disabled(preparation != nil)
                        .accessibilityIdentifier("prepareDeficienciesPDFButton")
                }

                if let rapportPret, let url = modele.urlRapport {
                    Section {
                        Label(rapportPret.confirmation, systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.green)
                            .accessibilityIdentifier("pdfReadyStatus")
                        Button("Afficher le PDF", systemImage: "doc.text.magnifyingglass") { apercuPDF = url }
                            .accessibilityIdentifier("openPDFButton")
                        ShareLink(item: url) { Label("Partager le PDF", systemImage: "square.and.arrow.up") }
                    }
                } else if preparation == nil, let erreur = modele.erreur {
                    Section {
                        Label(erreur, systemImage: "exclamationmark.circle").foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Rapports PDF")
            .navigationBarTitleDisplayMode(.inline)
            .quickLookPreview($apercuPDF)
            .sensoryFeedback(.success, trigger: modele.urlRapport) { _, url in url != nil }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } }
            }
            .onChange(of: modele.journalID) {
                if rapportPret == .journal {
                    rapportPret = nil
                    modele.urlRapport = nil
                }
            }
            .task(id: preparation) {
                guard let rapport = preparation else { return }
                // Laisser SwiftUI afficher la progression avant le rendu UIKit synchrone.
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
                preparer(rapport == .journal)
                rapportPret = modele.urlRapport == nil ? nil : rapport
                preparation = nil
            }
        }
    }

    private func bouton(_ rapport: Rapport, symbole: String) -> some View {
        Button {
            rapportPret = nil
            modele.urlRapport = nil
            preparation = rapport
        } label: {
            HStack {
                if preparation == rapport {
                    ProgressView().tint(rapport == .journal ? .white : .accentColor)
                    Text("Préparation du PDF…")
                } else {
                    Label(rapport.titre, systemImage: symbole)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 36)
        }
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
