import SwiftUI

struct ProjetSectionsView: View {
    private enum Sortie {
        case jour(Date), section(SectionProjet), retour, modifierProjet
    }

    let projet: Projet
    let dependances: DependancesChantier
    // La destination parente présente le formulaire. Cette liaison permet de différer son ouverture.
    @Binding var modification: Bool
    @Environment(\.dismiss) private var fermer
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    @State private var section: SectionProjet
    // Conserver le même éditeur pendant les recalculs de la vue et les changements d’onglet.
    @State private var journal: JournalViewModel
    @State private var sortieEnAttente: Sortie?
    @State private var confirmerSortie = false

    init(
        projet: Projet,
        section: SectionProjet,
        modification: Binding<Bool>,
        dependances: DependancesChantier
    ) {
        self.projet = projet
        self.dependances = dependances
        _modification = modification
        _section = State(initialValue: section)
        _journal = State(
            initialValue: JournalViewModel(
                projet: projet,
                journaux: dependances.repository,
                entreprises: dependances.repository,
                meteoService: dependances.meteo,
                fichiers: dependances.fichiers,
                date: dependances.maintenant
            )
        )
    }

    var body: some View {
        // Le changement d’onglet suit la même protection du brouillon que le bouton Retour.
        let selection = Binding(
            get: { section },
            set: { destination in demander(.section(destination)) }
        )

        TabView(selection: selection) {
            contenu(.apercu)
                .tabItem {
                    Label("Aperçu", systemImage: "rectangle.grid.2x2")
                }
                .tag(SectionProjet.apercu)
            contenu(.journal)
                .tabItem {
                    Label("Journal", systemImage: "book.closed")
                }
                .tag(SectionProjet.journal)
            contenu(.deficiences)
                .tabItem {
                    Label("Déficiences", systemImage: "checklist")
                }
                .tag(SectionProjet.deficiences)
        }
        .toolbarBackground(Color(uiColor: .systemGroupedBackground), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarBackButtonHidden(section == .journal && journal.aDesModifications)
        .toolbar {
            if section == .journal && journal.aDesModifications {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Projets", systemImage: "chevron.left") {
                        demander(.retour)
                    }
                    .accessibilityIdentifier("leaveProjectButton")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Modifier le projet", systemImage: "pencil") {
                    demander(.modifierProjet)
                }
                .accessibilityIdentifier("editProjectButton")
            }
        }
        .confirmationDialog(
            "Modifications non enregistrées",
            isPresented: $confirmerSortie,
            titleVisibility: .visible
        ) {
            Button("Enregistrer et continuer") {
                resoudre(.enregistrer)
            }
            Button("Abandonner les modifications", role: .destructive) {
                resoudre(.abandonner)
            }
            Button("Annuler", role: .cancel) {
                resoudre(.annuler)
            }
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
                projet: projet,
                journaux: dependances.repository,
                deficiences: dependances.repository,
                entreprises: dependances.repository,
                fichiers: dependances.fichiers,
                dateFixe: dependances.jourFixe,
                visible: section == .apercu,
                ouvrirJournal: { demander(.section(.journal)) },
                ouvrirDeficiences: { demander(.section(.deficiences)) }
            )
        case .journal:
            JournalProjetView(
                modele: journal,
                actif: section == .journal,
                demanderDate: { demander(.jour($0)) }
            )
        case .deficiences:
            DeficiencesProjetView(
                projet: projet,
                deficiences: dependances.repository,
                entreprises: dependances.repository,
                fichiers: dependances.fichiers,
                maintenant: dependances.maintenant,
                modeDemo: dependances.modeDemo
            )
        }
    }

    private func demander(_ sortie: Sortie) {
        if case .section(let cible) = sortie, cible == section {
            return
        }
        if case .jour(let date) = sortie,
            JourChantier.cle(pour: date, fuseau: projet.timeZoneIdentifier) == journal.jour
        {
            return
        }
        // Différer la destination tant que le brouillon n’a pas été enregistré ou abandonné.
        if section == .journal && journal.aDesModifications {
            sortieEnAttente = sortie
            confirmerSortie = true
        } else {
            executer(sortie)
        }
    }

    private func resoudre(_ choix: JournalViewModel.ChoixSortie) {
        defer {
            sortieEnAttente = nil
        }
        // Une annulation ou une sauvegarde en échec garde l’utilisateur dans l’éditeur.
        guard let sortieEnAttente, journal.autoriserSortie(choix) else {
            return
        }
        executer(sortieEnAttente)
    }

    private func executer(_ sortie: Sortie) {
        switch sortie {
        case .jour(let date):
            journal.changerDate(date)
        case .section(let cible):
            if section == .journal {
                journal.quitterEdition()
            }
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
