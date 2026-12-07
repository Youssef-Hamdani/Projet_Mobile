import XCTest
import SwiftData
@testable import JournalDeChantier

@MainActor
final class SiteJournalStoreTests: XCTestCase {
    private func fixture() throws -> (SwiftDataChantierRepository, FichiersChantier) {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: Projet.self, Entreprise.self, JournalChantier.self, Presence.self, Deficience.self, PhotoDeficience.self,
            configurations: configuration
        )
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fichiers = FichiersChantier(dossier: dossier)
        addTeardownBlock { try? FileManager.default.removeItem(at: dossier) }
        return (SwiftDataChantierRepository(context: ModelContext(container), fichiers: fichiers), fichiers)
    }

    private func projet(_ repository: SwiftDataChantierRepository, nom: String = "Chantier") throws -> Projet {
        try repository.enregistrerProjet(id: nil, brouillon: ProjetBrouillon(numero: "P-01", nom: nom, client: "Client", adresse: "Adresse"))
    }

    private func entreprise(_ repository: SwiftDataChantierRepository) throws -> Entreprise {
        try repository.enregistrerEntreprise(id: nil, brouillon: EntrepriseBrouillon(nom: "Électricité", corpsMetier: "Électricien", contact: "Contact"))
    }

    private func brouillonDeficience(entreprise: Entreprise, photos: [String], echeance: Date = .distantPast) -> DeficienceBrouillon {
        DeficienceBrouillon(titre: "Défaut", details: "Description", gravite: .majeure,
                            entrepriseID: entreprise.id, echeance: echeance, photoReferences: photos,
                            position: PositionChantier(latitude: 46, longitude: -73))
    }

    func testRefuseDeuxCreationsEtAutoriseModification() throws {
        let (repository, _) = try fixture()
        let chantier = try projet(repository)
        let premier = try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(travaux: "Avant"))
        XCTAssertThrowsError(try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(travaux: "Doublon")))
        let second = try repository.enregistrerJournal(id: premier.id, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(travaux: "Après"))
        XCTAssertEqual(premier.id, second.id)
        XCTAssertEqual(try repository.listerJournaux(projetID: chantier.id).count, 1)
        XCTAssertEqual(try repository.journal(projetID: chantier.id, jour: "2026-12-06")?.travaux, "Après")
    }

    func testJourIdentiqueDansDeuxProjetsResteIndependant() throws {
        let (repository, _) = try fixture()
        let premier = try projet(repository, nom: "Premier")
        let second = try projet(repository, nom: "Second")
        try repository.enregistrerJournal(id: nil, projetID: premier.id, jour: "2026-12-06", brouillon: JournalBrouillon(travaux: "A"))
        try repository.enregistrerJournal(id: nil, projetID: second.id, jour: "2026-12-06", brouillon: JournalBrouillon(travaux: "B"))
        XCTAssertEqual(try repository.listerJournaux(projetID: premier.id).map(\.travaux), ["A"])
        XCTAssertEqual(try repository.listerJournaux(projetID: second.id).map(\.travaux), ["B"])
    }

    func testPresenceValideeEtEffectifConserveLorsDeLaMiseAJour() throws {
        let (repository, _) = try fixture()
        let chantier = try projet(repository)
        let societe = try entreprise(repository)
        let negative = PresenceBrouillon(entrepriseID: societe.id, effectif: -1)
        XCTAssertThrowsError(try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(presences: [negative])))
        let inconnue = PresenceBrouillon(entrepriseID: UUID(), effectif: 1)
        XCTAssertThrowsError(try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(presences: [inconnue])))
        let presence = PresenceBrouillon(entrepriseID: societe.id, effectif: 3)
        XCTAssertThrowsError(try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(presences: [presence, presence])))
        let journal = try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(presences: [presence]))
        try repository.enregistrerJournal(id: journal.id, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(presences: [PresenceBrouillon(entrepriseID: societe.id, effectif: 0)]))
        let sauvegardees = try repository.listerPresences(journalID: journal.id)
        XCTAssertEqual(sauvegardees.count, 1)
        XCTAssertEqual(sauvegardees.first?.entrepriseID, societe.id)
        XCTAssertEqual(sauvegardees.first?.effectif, 0)
    }

    func testPhotoExistanteObligatoireAvantCreation() throws {
        let (repository, fichiers) = try fixture()
        let chantier = try projet(repository)
        let societe = try entreprise(repository)
        XCTAssertThrowsError(try repository.creerDeficience(projetID: chantier.id, brouillon: brouillonDeficience(entreprise: societe, photos: [])))
        XCTAssertThrowsError(try repository.creerDeficience(projetID: chantier.id, brouillon: brouillonDeficience(entreprise: societe, photos: ["absente.jpg"])))
        let photo = try fichiers.conserver(Data([1, 2, 3]), extensionFichier: "jpg")
        let deficience = try repository.creerDeficience(projetID: chantier.id, brouillon: brouillonDeficience(entreprise: societe, photos: [photo]))
        XCTAssertEqual(deficience.numeroAffiche, "D-001")
        XCTAssertEqual(deficience.photoReferences, [photo])
    }

    func testCycleInterditSautEtRetardDisparaitApresCorrection() throws {
        let (repository, fichiers) = try fixture()
        let chantier = try projet(repository)
        let societe = try entreprise(repository)
        let photo = try fichiers.conserver(Data([1]), extensionFichier: "jpg")
        let date = ISO8601DateFormatter().date(from: "2026-12-06T17:00:00Z")!
        let demain = ISO8601DateFormatter().date(from: "2026-12-07T17:00:00Z")!
        let deficience = try repository.creerDeficience(projetID: chantier.id, brouillon: brouillonDeficience(entreprise: societe, photos: [photo], echeance: date))
        XCTAssertFalse(deficience.estEnRetard(a: date, fuseau: "America/Toronto"))
        XCTAssertTrue(deficience.estEnRetard(a: demain, fuseau: "America/Toronto"))
        XCTAssertThrowsError(try repository.transitionDeficience(id: deficience.id, vers: .verifiee))
        XCTAssertEqual(deficience.statut, .ouverte)
        try repository.transitionDeficience(id: deficience.id, vers: .corrigee)
        XCTAssertFalse(deficience.estEnRetard(a: demain, fuseau: "America/Toronto"))
        try repository.transitionDeficience(id: deficience.id, vers: .verifiee)
        XCTAssertEqual(deficience.statut, .verifiee)
    }

    func testNumeroJamaisReutiliseApresSuppression() throws {
        let (repository, fichiers) = try fixture()
        let chantier = try projet(repository)
        let societe = try entreprise(repository)
        let photo = try fichiers.conserver(Data([1]), extensionFichier: "jpg")
        let brouillon = brouillonDeficience(entreprise: societe, photos: [photo])
        let premier = try repository.creerDeficience(projetID: chantier.id, brouillon: brouillon)
        let second = try repository.creerDeficience(projetID: chantier.id, brouillon: brouillon)
        XCTAssertEqual(premier.numeroAffiche, "D-001")
        XCTAssertEqual(second.numeroAffiche, "D-002")
        try repository.supprimerDeficience(id: second.id)
        XCTAssertTrue(fichiers.existe(photo))
        let suivant = try repository.creerDeficience(projetID: chantier.id, brouillon: brouillon)
        XCTAssertEqual(suivant.numeroAffiche, "D-003")
    }

    func testFuseauModifiableSansRenommerLeJourSauvegarde() throws {
        let (repository, _) = try fixture()
        let chantier = try projet(repository)
        let instant = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-02T04:30:00Z"))
        let initial = JourChantier.cle(pour: instant, fuseau: chantier.timeZoneIdentifier)
        XCTAssertEqual(initial, "2026-11-01")
        let journal = try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: initial, brouillon: .init())
        try repository.enregistrerProjet(id: chantier.id, brouillon: ProjetBrouillon(
            numero: chantier.numero, nom: chantier.nom, client: chantier.client, adresse: chantier.adresse,
            timeZoneIdentifier: "Europe/Paris"
        ))
        XCTAssertEqual(JourChantier.cle(pour: instant, fuseau: chantier.timeZoneIdentifier), "2026-11-02")
        XCTAssertEqual(try repository.journal(projetID: chantier.id, jour: initial)?.id, journal.id)
    }

    func testJournalSigneRefuseTouteNouvelleEcriture() throws {
        let (repository, fichiers) = try fixture()
        let chantier = try projet(repository)
        let journal = try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(travaux: "Original"))
        let signature = try fichiers.conserver(Data([1]), extensionFichier: "signature")
        try repository.signerJournal(id: journal.id, reference: signature)
        XCTAssertThrowsError(try repository.enregistrerJournal(id: journal.id, projetID: chantier.id, jour: "2026-12-06", brouillon: JournalBrouillon(travaux: "Modification")))
        XCTAssertThrowsError(try repository.signerJournal(id: journal.id, reference: signature))
        XCTAssertEqual(try repository.journal(projetID: chantier.id, jour: "2026-12-06")?.travaux, "Original")
    }

    func testIntemperiesDepassentLesSeuilsEtValeurManquante() throws {
        let (repository, _) = try fixture()
        let chantier = try projet(repository)
        func meteo(_ temperature: Double?, _ pluie: Double?) -> MeteoSaisie {
            MeteoSaisie(temperature: temperature, precipitations: pluie, conditions: nil, source: .manuelle, modifieeManuellement: true)
        }
        XCTAssertFalse(meteo(nil, nil).estIntemperie(pour: chantier))
        XCTAssertFalse(meteo(35, 10).estIntemperie(pour: chantier))
        XCTAssertFalse(meteo(-20, nil).estIntemperie(pour: chantier))
        XCTAssertTrue(meteo(35.1, nil).estIntemperie(pour: chantier))
        XCTAssertTrue(meteo(-20.1, nil).estIntemperie(pour: chantier))
        XCTAssertTrue(meteo(nil, 10.1).estIntemperie(pour: chantier))
    }

    func testModificationProjetEtEntrepriseConserveIdentite() throws {
        let (repository, _) = try fixture()
        let chantier = try projet(repository)
        let societe = try entreprise(repository)
        let idProjet = chantier.id
        let idSociete = societe.id
        try repository.enregistrerProjet(id: idProjet, brouillon: ProjetBrouillon(numero: "P-02", nom: "Modifié", client: "Client", adresse: "Adresse"))
        try repository.enregistrerEntreprise(id: idSociete, brouillon: EntrepriseBrouillon(nom: "Nouvelle entreprise", corpsMetier: "Plomberie", contact: "Contact"))
        XCTAssertEqual(try repository.listerProjets().count, 1)
        XCTAssertEqual(try repository.projet(id: idProjet)?.nom, "Modifié")
        XCTAssertEqual(try repository.listerEntreprises().count, 1)
        XCTAssertEqual(try repository.listerEntreprises().first?.nom, "Nouvelle entreprise")
    }
}
