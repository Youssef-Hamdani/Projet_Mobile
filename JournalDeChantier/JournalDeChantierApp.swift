import SwiftData
import SwiftUI

@main
@MainActor
struct JournalDeChantierApp: App {
    private let resultat: Result<DependancesChantier, Error>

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
                    AnyView(ProjetSectionsView(projet: projet, section: section, modification: modification, dependances: dependances))
                }
                .environment(\.locale, Locale(identifier: "fr_CA"))
                .task {
                    #if DEBUG
                    dependances.exporterDemoSiDemande()
                    #endif
                }
            case .failure(let erreur):
                ContentUnavailableView("Stockage indisponible", systemImage: "externaldrive.badge.exclamationmark",
                                       description: Text(erreur.localizedDescription))
            }
        }
    }
}

@MainActor
final class DependancesChantier {
    let container: ModelContainer
    let repository: SwiftDataChantierRepository
    let fichiers: FichiersChantier
    let meteo: any MeteoService
    let projetInitial: UUID?
    let sectionInitiale: SectionProjet
    let modeDemo: Bool
    let jourFixe: Date?
    private let dossier: URL

    var maintenant: Date { jourFixe ?? .now }

    init() throws {
        let schema = Schema([Projet.self, Entreprise.self, JournalChantier.self, Presence.self, Deficience.self, PhotoDeficience.self])
        let racine = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true)
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let preview = arguments.contains("--preview")
        modeDemo = !preview && arguments.contains("--demo")
        let test = preview || modeDemo
        if test {
            jourFixe = Date(timeIntervalSince1970: 1_795_724_000)
        } else {
            jourFixe = nil
        }
        sectionInitiale = switch arguments.dropFirst().last {
        case "journal": .journal
        case "deficiences": .deficiences
        default: .apercu
        }
        dossier = racine.appendingPathComponent(preview ? "JDCPreview" : (modeDemo ? "JDCDemo" : "JournalDeChantier"))
        if (preview || (modeDemo && arguments.contains("--reset-demo"))),
           FileManager.default.fileExists(atPath: dossier.path) {
            try FileManager.default.removeItem(at: dossier)
        }
        if test { meteo = MeteoDemoService() } else { meteo = OpenMeteoService() }
        #else
        modeDemo = false
        jourFixe = nil
        sectionInitiale = .apercu
        dossier = racine.appendingPathComponent("JournalDeChantier")
        meteo = OpenMeteoService()
        #endif
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        fichiers = FichiersChantier(dossier: dossier.appendingPathComponent("Pieces"))
        let configuration = ModelConfiguration(schema: schema, url: dossier.appendingPathComponent("chantier.store"))
        container = try ModelContainer(for: schema, configurations: [configuration])
        let contexte = container.mainContext
        contexte.autosaveEnabled = false
        repository = SwiftDataChantierRepository(context: contexte, fichiers: fichiers)
        #if DEBUG
        projetInitial = preview ? try DonneesDemo.preparer(repository: repository, fichiers: fichiers, date: jourFixe ?? .now) : nil
        #else
        projetInitial = nil
        #endif
    }

    #if DEBUG
    func exporterDemoSiDemande() {
        guard modeDemo, ProcessInfo.processInfo.arguments.contains("--export-demo") else { return }
        do {
            try DonneesDemo.exporter(projets: repository, entreprises: repository, journaux: repository,
                                    deficiences: repository, url: dossier.appendingPathComponent("snapshot.json"))
        } catch {
            print("Export de démonstration impossible : \(error.localizedDescription)")
        }
    }
    #endif
}
