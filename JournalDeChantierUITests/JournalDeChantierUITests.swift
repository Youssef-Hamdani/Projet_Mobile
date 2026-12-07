import XCTest

final class JournalDeChantierUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func capture(_ nom: String) {
        let piece = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        add(piece)
    }

    private func saisir(_ element: XCUIElement, _ texte: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 10))
        element.tap()
        element.typeText(texte)
    }

    private func remplacer(_ element: XCUIElement, par texte: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 10))
        element.tap()
        let valeur = element.value as? String ?? ""
        element.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: valeur.count) + texte)
    }

    private func rendreVisible(_ element: XCUIElement, dans app: XCUIApplication) {
        for _ in 0..<6 where !element.isHittable { app.swipeUp() }
        XCTAssertTrue(element.waitForExistence(timeout: 5))
    }

    private func attendreStatut(_ statut: String, dans app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let ligneStatut = app.descendants(matching: .any)["deficiencyStatus"]
        let attendu = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND value == %@", statut),
                                                object: ligneStatut)
        XCTAssertEqual(XCTWaiter.wait(for: [attendu], timeout: 8), .completed, file: file, line: line)
    }

    func testCreationModificationEtPersistanceSurDisqueIsole() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--reset-demo"]
        app.launch()
        XCTAssertTrue(app.buttons["addProjectButton"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Aucun projet"].exists)
        capture("01-projets-vides")

        app.buttons["addProjectButton"].tap()
        saisir(app.textFields["projectNumberField"], "P-101")
        saisir(app.textFields["projectNameField"], "Projet UI")
        saisir(app.textFields["projectClientField"], "Client UI")
        saisir(app.textFields["projectAddressField"], "10 rue Centrale")
        app.buttons["saveProjectButton"].tap()
        XCTAssertTrue(app.staticTexts["Projet UI"].waitForExistence(timeout: 10))

        app.buttons["companiesButton"].tap()
        app.buttons["addCompanyButton"].tap()
        saisir(app.textFields["companyNameField"], "Entreprise UI")
        saisir(app.textFields["companyTradeField"], "Plomberie")
        saisir(app.textFields["companyContactField"], "Contact UI")
        app.buttons["saveCompanyButton"].tap()
        XCTAssertTrue(app.staticTexts["Entreprise UI"].waitForExistence(timeout: 10))
        app.staticTexts["Entreprise UI"].tap()
        remplacer(app.textFields["companyTradeField"], par: "Électricité")
        app.buttons["saveCompanyButton"].tap()
        XCTAssertTrue(app.staticTexts["Électricité"].waitForExistence(timeout: 10))
        capture("02-entreprises")
        app.buttons["Fermer"].tap()

        app.staticTexts["Projet UI"].tap()
        XCTAssertTrue(app.buttons["editProjectButton"].waitForExistence(timeout: 10))
        app.buttons["editProjectButton"].tap()
        remplacer(app.textFields["projectNameField"], par: "Projet UI modifié")
        app.buttons["saveProjectButton"].tap()
        XCTAssertTrue(app.navigationBars["Projet UI modifié"].waitForExistence(timeout: 10))
        capture("02-projet-modifie")

        app.tabBars.buttons["Journal"].tap()
        let picker = app.buttons["attendanceCompanyPicker"]
        rendreVisible(picker, dans: app)
        picker.tap()
        app.buttons["Entreprise UI"].tap()
        app.buttons["addAttendanceButton"].tap()
        let travaux = app.descendants(matching: .any)["journalWorksField"]
        rendreVisible(travaux, dans: app)
        saisir(travaux, "Travaux UI persistés")
        let sauvegarder = app.buttons["saveJournalButton"]
        rendreVisible(sauvegarder, dans: app)
        sauvegarder.tap()
        XCTAssertTrue(app.staticTexts["Brouillon enregistré"].waitForExistence(timeout: 10))
        capture("03-journal-enregistre")

        app.tabBars.buttons["Déficiences"].tap()
        let ajouterDeficience = app.buttons["addDeficiencyButton"]
        XCTAssertTrue(ajouterDeficience.waitForExistence(timeout: 5))
        ajouterDeficience.tap()
        saisir(app.textFields["deficiencyTitleField"], "Défaut UI")
        saisir(app.descendants(matching: .any)["deficiencyDescriptionField"], "Description du défaut")
        app.buttons["deficiencyCompanyPicker"].tap()
        app.buttons["Entreprise UI"].tap()
        let photo = app.buttons["demoPhotoButton"]
        rendreVisible(photo, dans: app)
        photo.tap()
        let position = app.buttons["demoLocationButton"]
        rendreVisible(position, dans: app)
        position.tap()
        app.buttons["saveDeficiencyButton"].tap()
        let defect = app.staticTexts["D-001 · Défaut UI"]
        XCTAssertTrue(defect.waitForExistence(timeout: 10))
        defect.tap()
        let avancer = app.buttons["advanceDeficiencyStatusButton"]
        XCTAssertTrue(avancer.waitForExistence(timeout: 10))
        avancer.tap()
        attendreStatut("Corrigée", dans: app)
        capture("04-deficience-corrigee")
        avancer.tap()
        attendreStatut("Vérifiée", dans: app)

        app.terminate()
        app.launchArguments = ["--demo"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Projet UI modifié"].waitForExistence(timeout: 10))
        app.buttons["companiesButton"].tap()
        XCTAssertTrue(app.staticTexts["Entreprise UI"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Électricité"].exists)
        app.buttons["Fermer"].tap()
        app.staticTexts["Projet UI modifié"].tap()
        app.tabBars.buttons["Journal"].tap()
        let presenceRelue = app.staticTexts["Entreprise UI"]
        rendreVisible(presenceRelue, dans: app)
        XCTAssertTrue(presenceRelue.exists)
        let travauxRelus = app.descendants(matching: .any)["journalWorksField"]
        rendreVisible(travauxRelus, dans: app)
        XCTAssertEqual(travauxRelus.value as? String, "Travaux UI persistés")
        app.tabBars.buttons["Déficiences"].tap()
        XCTAssertTrue(app.staticTexts["D-001 · Défaut UI"].waitForExistence(timeout: 10))
        app.staticTexts["D-001 · Défaut UI"].tap()
        attendreStatut("Vérifiée", dans: app)
        let photoRelue = app.descendants(matching: .any)["deficiencyPhoto"].firstMatch
        rendreVisible(photoRelue, dans: app)
        XCTAssertTrue(photoRelue.exists)
        capture("05-apres-relancement")
        app.terminate()
        app.launchArguments = ["--demo", "--export-demo"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Projet UI modifié"].waitForExistence(timeout: 10))
    }

    func testJournalModifieDemandeConfirmationSectionEtRetour() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview", "journal"]
        app.launch()
        let travaux = app.descendants(matching: .any)["journalWorksField"]
        rendreVisible(travaux, dans: app)
        saisir(travaux, " Ajout non enregistré.")
        let terminer = app.buttons["Terminé"]
        if terminer.exists { terminer.tap() }

        app.tabBars.buttons["Aperçu"].tap()
        let annuler = app.buttons["Annuler"]
        XCTAssertTrue(annuler.waitForExistence(timeout: 5))
        annuler.tap()
        XCTAssertTrue((travaux.value as? String ?? "").contains("Ajout non enregistré."))

        let retour = app.buttons["leaveProjectButton"]
        XCTAssertTrue(retour.waitForExistence(timeout: 5))
        retour.tap()
        let abandonner = app.buttons["Abandonner les modifications"]
        XCTAssertTrue(abandonner.waitForExistence(timeout: 5))
        abandonner.tap()
        XCTAssertTrue(app.navigationBars["Projets"].waitForExistence(timeout: 10))
    }

    func testSignerAvecUnTraceTactileEtVerrouillerLeJournal() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview", "apercu"]
        app.launch()
        let raccourci = app.buttons["quickJournalButton"]
        rendreVisible(raccourci, dans: app)
        raccourci.tap()

        let ouvrirSignature = app.buttons["signJournalButton"]
        rendreVisible(ouvrirSignature, dans: app)
        ouvrirSignature.tap()
        let toile = app.descendants(matching: .any)["signatureCanvas"].firstMatch
        XCTAssertTrue(toile.waitForExistence(timeout: 8))
        let signer = app.buttons["confirmSignatureButton"]
        XCTAssertFalse(signer.isEnabled)
        let debut = toile.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.4))
        let fin = toile.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.62))
        debut.press(forDuration: 0.08, thenDragTo: fin)
        let activation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: signer)
        XCTAssertEqual(XCTWaiter.wait(for: [activation], timeout: 5), .completed)
        capture("signature-tactile")
        signer.tap()
        let verrou = app.descendants(matching: .any)["signedJournalStatus"].firstMatch
        for _ in 0..<4 where !verrou.isHittable { app.swipeDown() }
        XCTAssertTrue(verrou.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["saveJournalButton"].exists)
    }

    func testApercuFixture() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview", "apercu"]
        app.launch()
        XCTAssertTrue(app.navigationBars["École secondaire"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Suivi du chantier"].waitForExistence(timeout: 10))
        capture("preview-apercu")
    }

    func testPreparationDesDeuxRapportsDonneUnResultatVisible() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview", "apercu"]
        app.launch()
        let rapports = app.buttons["quickReportsButton"]
        rendreVisible(rapports, dans: app)
        rapports.tap()

        let statut = app.staticTexts["pdfReadyStatus"]
        let ouvrir = app.buttons["openPDFButton"]
        XCTAssertFalse(ouvrir.exists)
        app.buttons["prepareJournalPDFButton"].tap()
        XCTAssertTrue(statut.waitForExistence(timeout: 10))
        XCTAssertTrue(statut.label.contains("Journal PDF prêt"))
        XCTAssertTrue(ouvrir.exists)
        capture("rapport-journal-pret")

        app.buttons["prepareDeficienciesPDFButton"].tap()
        let confirmation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "Rapport des déficiences prêt"), object: statut)
        XCTAssertEqual(XCTWaiter.wait(for: [confirmation], timeout: 10), .completed)
        XCTAssertTrue(ouvrir.exists)
    }

    func testJournalFixture() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview", "journal"]
        app.launch()
        XCTAssertTrue(app.navigationBars["École secondaire"].waitForExistence(timeout: 10))
        let meteo = app.descendants(matching: .any)["journalWeatherSummary"].firstMatch
        XCTAssertTrue(meteo.waitForExistence(timeout: 10))
        capture("preview-journal-meteo")
        let travaux = app.descendants(matching: .any)["journalWorksField"]
        rendreVisible(travaux, dans: app)
        XCTAssertEqual(travaux.value as? String, "Pose des cloisons et contrôle des ouvertures.")
        XCTAssertFalse(app.staticTexts["signedJournalStatus"].exists)
        capture("preview-journal")
    }

    func testDeficiencesFixture() {
        let app = XCUIApplication()
        app.launchArguments = ["--preview", "deficiences"]
        app.launch()
        XCTAssertTrue(app.navigationBars["École secondaire"].waitForExistence(timeout: 10))
        let defaut = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Vitre endommagée")).firstMatch
        rendreVisible(defaut, dans: app)
        XCTAssertTrue(defaut.exists)
        capture("preview-deficiences")
    }
}
