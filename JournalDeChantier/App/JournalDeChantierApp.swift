import SwiftUI

@main
@MainActor
struct JournalDeChantierApp: App {
    private let resultat: Result<DependancesChantier, Error>

    // Le résultat de l’initialisation est partagé par les écrans et permet d’afficher une erreur de stockage.
    init() {
        resultat = Result { try DependancesChantier() }
    }

    var body: some Scene {
        WindowGroup {
            switch resultat {
            case .success(let dependances):
                ProjetsView(
                    projets: dependances.repository,
                    entreprises: dependances.repository,
                    section: dependances.sectionInitiale,
                    projetID: dependances.projetInitial
                ) { projet, section, modification in
                    AnyView(
                        ProjetSectionsView(
                            projet: projet,
                            section: section,
                            modification: modification,
                            dependances: dependances
                        )
                    )
                }
                .environment(\.locale, Locale(identifier: "fr_CA"))
                .task {
                    #if DEBUG
                    dependances.exporterDemoSiDemande()
                    #endif
                }
            case .failure(let erreur):
                ContentUnavailableView(
                    "Stockage indisponible",
                    systemImage: "externaldrive.badge.exclamationmark",
                    description: Text(erreur.localizedDescription)
                )
            }
        }
    }
}
