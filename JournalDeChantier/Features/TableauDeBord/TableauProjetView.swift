import SwiftUI

struct TableauProjetView: View {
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
            let indicateurs = IndicateursChantier(
                projet: projet,
                journaux: modele.listeJournaux,
                deficiences: modele.listeDeficiences,
                date: dateFixe ?? contexte.date
            )
            ApercuProjetView(
                projet: projet,
                ouvertes: indicateurs.ouvertes,
                enRetard: indicateurs.enRetard,
                intemperies: indicateurs.intemperies,
                etatJournal: indicateurs.etatJournal,
                ouvrirJournal: ouvrirJournal,
                ouvrirDeficiences: ouvrirDeficiences,
                ouvrirRapport: {
                    modele.urlRapport = nil
                    modele.journalID = indicateurs.journalDuJour?.id ?? modele.listeJournaux.first?.id
                    rapportOuvert = true
                }
            )
        }
        .onAppear(perform: actualiser)
        .onChange(of: visible) { _, active in
            if active {
                actualiser()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                actualiser()
            }
        }
        .sheet(isPresented: $rapportOuvert) {
            RapportsProjetView(modele: modele) { quotidien in
                modele.preparerRapport(
                    projet: projet,
                    journaux: journaux,
                    entreprises: entreprises,
                    fichiers: fichiers,
                    quotidien: quotidien
                )
            }
        }
        .alert(
            "Chargement impossible",
            isPresented: Binding(
                get: { modele.erreur != nil && !rapportOuvert },
                set: {
                    if !$0 {
                        modele.erreur = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                modele.erreur = nil
            }
        } message: {
            Text(modele.erreur ?? "")
        }
    }

    private func actualiser() {
        modele.actualiser(projet: projet, journaux: journaux, deficiences: deficiences)
    }
}
