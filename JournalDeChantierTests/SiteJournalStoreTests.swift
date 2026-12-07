import XCTest
import SwiftData
import PDFKit
import PencilKit
import UIKit
@testable import JournalDeChantier

@MainActor
private final class MeteoControlee: MeteoService {
    var debut: XCTestExpectation?
    private(set) var nombreRequetes = 0
    private var attente: CheckedContinuation<MeteoSaisie, Error>?

    func obtenir(position: PositionChantier, jour: String, fuseau: String) async throws -> MeteoSaisie {
        nombreRequetes += 1
        return try await withCheckedThrowingContinuation { continuation in
            attente = continuation
            debut?.fulfill()
        }
    }

    func repondre(_ temperature: Double) {
        let continuation = attente
        attente = nil
        continuation?.resume(returning: MeteoSaisie(temperature: temperature, precipitations: 0,
                                                     conditions: "Couvert", source: .api, modifieeManuellement: false))
    }
}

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

    private func date(_ valeur: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: valeur))
    }

    private func journalEdition(avecPosition: Bool = false) throws -> (JournalViewModel, SwiftDataChantierRepository, MeteoControlee) {
        let (repository, fichiers) = try fixture()
        let position = avecPosition ? PositionChantier(latitude: 46, longitude: -73) : nil
        let projet = try repository.enregistrerProjet(id: nil, brouillon: ProjetBrouillon(
            numero: "P-01", nom: "Chantier", client: "Client", adresse: "Adresse", position: position
        ))
        let meteo = MeteoControlee()
        let modele = JournalViewModel(projet: projet, journaux: repository, entreprises: repository,
                                      meteoService: meteo, fichiers: fichiers, date: try date("2026-12-06T17:00:00Z"))
        return (modele, repository, meteo)
    }

    func testEchecEnregistrementRefuseSortieEtConserveBrouillon() async throws {
        let (modele, repository, _) = try journalEdition()
        await modele.charger()
        XCTAssertFalse(modele.aDesModifications)
        modele.travaux = "Coulage"
        modele.precipitations = "-1"
        XCTAssertFalse(modele.autoriserSortie(.annuler))
        XCTAssertFalse(modele.autoriserSortie(.enregistrer))
        XCTAssertTrue(modele.aDesModifications)
        XCTAssertEqual(modele.travaux, "Coulage")
        XCTAssertNil(try repository.journal(projetID: modele.projet.id, jour: modele.jour))
        modele.precipitations = "2"
        XCTAssertTrue(modele.autoriserSortie(.enregistrer))
        XCTAssertFalse(modele.aDesModifications)
        let ancienJour = modele.jour
        modele.changerDate(try date("2026-12-07T17:00:00Z"))
        await modele.charger()
        XCTAssertTrue(modele.travaux.isEmpty)
        XCTAssertEqual(try repository.journal(projetID: modele.projet.id, jour: ancienJour)?.travaux, "Coulage")
    }

    func testMeteoPrefillPropreEtValeurManuelleProtegee() async throws {
        let (modele, _, meteo) = try journalEdition(avecPosition: true)
        let debut = expectation(description: "préremplissage")
        meteo.debut = debut
        let chargement = Task { await modele.charger() }
        await fulfillment(of: [debut], timeout: 3)
        meteo.repondre(10)
        await chargement.value
        XCTAssertEqual(modele.temperature, "10.0")
        XCTAssertFalse(modele.aDesModifications)
        modele.temperature = "12"
        await modele.recupererMeteo()
        XCTAssertEqual(meteo.nombreRequetes, 1)
        XCTAssertTrue(modele.enregistrer())
        await modele.charger()
        await modele.recupererMeteo()
        XCTAssertEqual(meteo.nombreRequetes, 1)
        XCTAssertTrue(modele.meteoManuelleProtegee)
        let demande = expectation(description: "remplacement confirmé")
        meteo.debut = demande
        let remplacement = Task { await modele.recupererMeteo(remplacerManuelle: true) }
        await fulfillment(of: [demande], timeout: 3)
        meteo.repondre(15)
        await remplacement.value
        XCTAssertEqual(modele.temperature, "15.0")
        XCTAssertTrue(modele.aDesModifications)
    }

    func testReponseMeteoIgnoreeApresSaisieChangementDeJourEtSignature() async throws {
        let (modele, repository, meteo) = try journalEdition(avecPosition: true)
        try repository.enregistrerJournal(id: nil, projetID: modele.projet.id, jour: modele.jour, brouillon: .init())
        await modele.charger()

        let debutSaisie = expectation(description: "requête avant saisie")
        meteo.debut = debutSaisie
        let pendantSaisie = Task { await modele.recupererMeteo() }
        await fulfillment(of: [debutSaisie], timeout: 3)
        modele.temperature = "8"
        modele.temperature = ""
        meteo.repondre(10)
        await pendantSaisie.value
        XCTAssertTrue(modele.temperature.isEmpty)

        let debutJour = expectation(description: "requête du premier jour")
        meteo.debut = debutJour
        let ancienJour = Task { await modele.recupererMeteo() }
        await fulfillment(of: [debutJour], timeout: 3)
        modele.changerDate(try date("2026-12-07T17:00:00Z"))
        try repository.enregistrerJournal(id: nil, projetID: modele.projet.id, jour: modele.jour, brouillon: .init())
        await modele.charger()
        meteo.repondre(18)
        await ancienJour.value
        XCTAssertTrue(modele.temperature.isEmpty)

        let debutSignature = expectation(description: "requête avant signature")
        meteo.debut = debutSignature
        let avantSignature = Task { await modele.recupererMeteo() }
        await fulfillment(of: [debutSignature], timeout: 3)
        XCTAssertTrue(modele.signer(dessinSignature()))
        meteo.repondre(22)
        await avantSignature.value
        XCTAssertTrue(modele.verrouille)
        XCTAssertTrue(modele.temperature.isEmpty)
    }

    private func dessinSignature(couleur: UIColor = .black) -> PKDrawing {
        let points = [CGPoint(x: 10, y: 12), CGPoint(x: 24, y: 30), CGPoint(x: 45, y: 9)].enumerated().map { index, point in
            PKStrokePoint(location: point, timeOffset: Double(index) * 0.1, size: CGSize(width: 5, height: 5),
                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let trace = PKStrokePath(controlPoints: points, creationDate: .now)
        return PKDrawing(strokes: [PKStroke(ink: PKInk(.pen, color: couleur), path: trace, transform: .identity, mask: nil)])
    }

    func testIndicateursAuChangementDeJourEtApresCorrection() throws {
        let (repository, fichiers) = try fixture()
        let chantier = try projet(repository)
        let employeur = try entreprise(repository)
        let photo = try fichiers.conserver(Data([1]), extensionFichier: "jpg")
        let avant = try date("2026-12-07T04:59:00Z")
        let apres = try date("2026-12-07T05:00:00Z")
        let fiche = try repository.creerDeficience(projetID: chantier.id, brouillon: brouillonDeficience(entreprise: employeur, photos: [photo], echeance: avant))
        let meteo = MeteoSaisie(temperature: 7, precipitations: 12, conditions: "Pluie", source: .manuelle, modifieeManuellement: true)
        let journal = try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: .init(meteo: meteo))
        let signature = try fichiers.conserver(Data([1]), extensionFichier: "signature")
        try repository.signerJournal(id: journal.id, reference: signature)
        let veille = IndicateursChantier(projet: chantier, journaux: [journal], deficiences: [fiche], date: avant)
        XCTAssertEqual(veille.etatJournal, "Signé")
        XCTAssertEqual(veille.enRetard, 0)
        let lendemain = IndicateursChantier(projet: chantier, journaux: [journal], deficiences: [fiche], date: apres)
        XCTAssertEqual(lendemain.enRetard, 1)
        XCTAssertEqual(lendemain.etatJournal, "À créer")
        XCTAssertEqual(lendemain.intemperies, 1)
        try repository.transitionDeficience(id: fiche.id, vers: .corrigee)
        try repository.enregistrerProjet(id: chantier.id, brouillon: .init(
            numero: chantier.numero, nom: chantier.nom, client: chantier.client, adresse: chantier.adresse, seuilPluieMM: 13
        ))
        let corrige = IndicateursChantier(projet: chantier, journaux: [journal], deficiences: [fiche], date: apres)
        XCTAssertEqual(corrige.ouvertes, 0)
        XCTAssertEqual(corrige.enRetard, 0)
        XCTAssertEqual(corrige.intemperies, 0)
    }

    func testRapportsPDFAvecSignaturePhotoEtPagination() throws {
        let (repository, fichiers) = try fixture()
        let chantier = try projet(repository)
        let societe = try entreprise(repository)
        let rendu = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 100)).image { contexte in
            UIColor.systemOrange.setFill()
            contexte.fill(CGRect(x: 0, y: 0, width: 200, height: 100))
        }
        let photo = try fichiers.conserver(try XCTUnwrap(rendu.jpegData(compressionQuality: 0.8)), extensionFichier: "jpg")
        try repository.creerDeficience(projetID: chantier.id, brouillon: brouillonDeficience(entreprise: societe, photos: [photo]))
        let observations = [
            "Le dégagement du corridor est terminé. Les matériaux réutilisables sont déposés dans la zone de stockage.",
            "Les boîtes électriques ont été vérifiées avant la fermeture des murs. Une prise reste à déplacer.",
            "L’équipe a contrôlé l’aplomb des cloisons. Les écarts relevés seront repris à la prochaine intervention.",
            "La livraison a été réceptionnée et le bon a été vérifié. Le matériel est protégé pour la nuit.",
            "Le passage près de l’escalier a été sécurisé. L’accès au chantier reste libre pour les autres équipes.",
            "La percée prévue a été repérée sur le mur. Le contremaître attend la confirmation avant de poursuivre.",
        ]
        let reperes = (0..<24).map { index in
            "Secteur \(index / 6 + 1), contrôle \(index % 6 + 1)"
        }
        let consigne = "Accès maintenu pour les équipes."
        let notes = reperes.enumerated().map { index, repere in
            "\(repere). \(observations[index % observations.count])"
        }
        let travaux = ([consigne] + notes + [consigne, "Fin de la tournée de chantier."]).joined(separator: "\n\n")
        let journal = try repository.enregistrerJournal(id: nil, projetID: chantier.id, jour: "2026-12-06", brouillon: .init(
            travaux: travaux,
            presences: [PresenceBrouillon(entrepriseID: societe.id, effectif: 4)]
        ))
        let signature = try fichiers.conserver(dessinSignature(couleur: .white).dataRepresentation(), extensionFichier: "signature")
        try repository.signerJournal(id: journal.id, reference: signature)
        let modele = TableauProjetViewModel()
        modele.actualiser(projet: chantier, journaux: repository, deficiences: repository)
        modele.journalID = journal.id
        for quotidien in [true, false] {
            modele.preparerRapport(projet: chantier, journaux: repository, entreprises: repository, fichiers: fichiers, quotidien: quotidien)
            let url = try XCTUnwrap(modele.urlRapport, modele.erreur ?? "")
            defer { try? FileManager.default.removeItem(at: url) }
            let pdf = try XCTUnwrap(PDFDocument(url: url))
            let contenu = (0..<pdf.pageCount).compactMap { pdf.page(at: $0)?.string }
                .joined(separator: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
            XCTAssertTrue(contenu.contains("Chantier"))
            if quotidien {
                XCTAssertGreaterThan(pdf.pageCount, 1)
                var prochainePosition = contenu.startIndex
                for repere in reperes + ["Fin de la tournée de chantier."] {
                    XCTAssertEqual(contenu.components(separatedBy: repere).count - 1, 1, repere)
                    let plage = try XCTUnwrap(contenu.range(of: repere, range: prochainePosition..<contenu.endIndex), repere)
                    prochainePosition = plage.upperBound
                }
                XCTAssertEqual(contenu.components(separatedBy: consigne).count - 1, 2)
                XCTAssertTrue(contenu.contains("Électricité"))
                XCTAssertEqual(contenu.components(separatedBy: "Signature du journal").count - 1, 1)
                let page = try XCTUnwrap(pdf.page(at: pdf.pageCount - 1)?.pageRef)
                let contexte = try XCTUnwrap(CGContext(data: nil, width: 612, height: 792,
                    bitsPerComponent: 8, bytesPerRow: 612 * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                contexte.setFillColor(UIColor.white.cgColor)
                contexte.fill(CGRect(x: 0, y: 0, width: 612, height: 792))
                contexte.drawPDFPage(page)
                let pixels = try XCTUnwrap(contexte.data).assumingMemoryBound(to: UInt8.self)
                let pixelsNoirs = stride(from: 0, to: 612 * 792 * 4, by: 4).filter { pixel in
                    pixels[pixel] < 12 && pixels[pixel + 1] < 12 && pixels[pixel + 2] < 12
                }.count
                XCTAssertGreaterThan(pixelsNoirs, 15, "L’encre de la signature doit être visible sur la page.")
                XCTAssertLessThan(pixelsNoirs, 700, "Le fond de l’image ne doit pas masquer le tracé.")
            } else {
                XCTAssertTrue(contenu.contains("D-001"))
                XCTAssertTrue(contenu.contains("Photo 1"))
            }
            let piece = XCTAttachment(contentsOfFile: url)
            piece.name = quotidien ? "rapport-journal-signe.pdf" : "rapport-deficiences.pdf"
            piece.lifetime = .keepAlways
            add(piece)
        }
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
