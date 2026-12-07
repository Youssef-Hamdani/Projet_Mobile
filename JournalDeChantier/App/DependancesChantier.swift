import Foundation
import SwiftData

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

    var maintenant: Date {
        jourFixe ?? .now
    }

    init() throws {
        let schema = Schema([
            Projet.self,
            Entreprise.self,
            JournalChantier.self,
            Presence.self,
            Deficience.self,
            PhotoDeficience.self
        ])

        let racine = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let modeApercu = arguments.contains("--preview")
        modeDemo = !modeApercu && arguments.contains("--demo")
        let utiliseDonneesSynthetiques = modeApercu || modeDemo
        if utiliseDonneesSynthetiques {
            jourFixe = Date(timeIntervalSince1970: 1_795_724_000)
        } else {
            jourFixe = nil
        }
        sectionInitiale =
            switch arguments.dropFirst().last {
            case "journal":
                .journal
            case "deficiences":
                .deficiences
            default:
                .apercu
            }

        // Isoler les données synthétiques et conserver la démonstration entre deux lancements.
        let nomDossier: String
        if modeApercu {
            nomDossier = "JDCPreview"
        } else if modeDemo {
            nomDossier = "JDCDemo"
        } else {
            nomDossier = "JournalDeChantier"
        }
        dossier = racine.appendingPathComponent(nomDossier)

        let reinitialiser = modeApercu || (modeDemo && arguments.contains("--reset-demo"))
        if reinitialiser && FileManager.default.fileExists(atPath: dossier.path) {
            try FileManager.default.removeItem(at: dossier)
        }

        if utiliseDonneesSynthetiques {
            meteo = MeteoDemoService()
        } else {
            meteo = OpenMeteoService()
        }
        #else
        modeDemo = false
        jourFixe = nil
        sectionInitiale = .apercu
        dossier = racine.appendingPathComponent("JournalDeChantier")
        meteo = OpenMeteoService()
        #endif
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        fichiers = FichiersChantier(dossier: dossier.appendingPathComponent("Pieces"))
        let configuration = ModelConfiguration(
            schema: schema,
            url: dossier.appendingPathComponent("chantier.store")
        )
        // Le conteneur ouvre le magasin sur disque. Le contexte suit les écritures en cours.
        container = try ModelContainer(for: schema, configurations: [configuration])
        let contexte = container.mainContext
        // Le dépôt choisit quand sauvegarder les mutations qui forment une même opération.
        contexte.autosaveEnabled = false
        repository = SwiftDataChantierRepository(context: contexte, fichiers: fichiers)
        #if DEBUG
        if modeApercu {
            projetInitial = try DonneesDemo.preparer(
                repository: repository,
                fichiers: fichiers,
                date: jourFixe ?? .now
            )
        } else {
            projetInitial = nil
        }
        #else
        projetInitial = nil
        #endif
    }

    #if DEBUG
    func exporterDemoSiDemande() {
        guard modeDemo, ProcessInfo.processInfo.arguments.contains("--export-demo") else {
            return
        }
        do {
            try DonneesDemo.exporter(
                projets: repository,
                entreprises: repository,
                journaux: repository,
                deficiences: repository,
                url: dossier.appendingPathComponent("snapshot.json")
            )
        } catch {
            print("Export de démonstration impossible : \(error.localizedDescription)")
        }
    }
    #endif
}
