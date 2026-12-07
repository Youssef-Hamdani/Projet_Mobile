import Observation
import PencilKit
import SwiftUI

@MainActor
@Observable
final class JournalViewModel {
    let projet: Projet
    let journaux: any JournalRepository
    let entreprisesRepository: any EntrepriseRepository
    let meteoService: any MeteoService
    let fichiers: FichiersChantier
    private(set) var date: Date
    var travaux = ""
    var temperature = "" { didSet { if oldValue != temperature { invaliderMeteo() } } }
    var precipitations = "" { didSet { if oldValue != precipitations { invaliderMeteo() } } }
    var conditions = "" { didSet { if oldValue != conditions { invaliderMeteo() } } }
    var entrepriseID: UUID?
    var effectif = 1
    private(set) var entreprises: [Entreprise] = []
    private(set) var presences: [PresenceBrouillon] = []
    private(set) var journal: JournalChantier?
    private(set) var charge = false
    private(set) var rechercheMeteo = false
    private var rechercheID = UUID()
    private var meteoOriginale: MeteoSaisie?
    private struct EtatEdition: Equatable {
        let travaux: String
        var meteo: [String]
        let presences: [PresenceBrouillon]
    }
    private var reference: EtatEdition?
    var erreur: String?
    var confirmation: String?

    init(projet: Projet, journaux: any JournalRepository, entreprises: any EntrepriseRepository,
         meteoService: any MeteoService, fichiers: FichiersChantier, date: Date) {
        self.projet = projet
        self.journaux = journaux
        entreprisesRepository = entreprises
        self.meteoService = meteoService
        self.fichiers = fichiers
        self.date = date
    }

    var jour: String { JourChantier.cle(pour: date, fuseau: projet.timeZoneIdentifier) }
    var verrouille: Bool { journal?.signatureReference != nil }
    private var champsMeteo: [String] { [temperature, precipitations, conditions] }
    private var edition: EtatEdition { EtatEdition(travaux: travaux, meteo: champsMeteo, presences: presences) }
    var aDesModifications: Bool { charge && !verrouille && reference != edition }
    var meteoManuelleProtegee: Bool {
        let origine = meteoOriginale
        return origine?.source == .manuelle || origine?.modifieeManuellement == true ||
            [origine?.temperature.map { String($0) } ?? "",
             origine?.precipitations.map { String($0) } ?? "", origine?.conditions ?? ""] != champsMeteo
    }

    enum ChoixSortie { case enregistrer, abandonner, annuler }

    func autoriserSortie(_ choix: ChoixSortie) -> Bool {
        switch choix {
        case .enregistrer: return enregistrer()
        case .abandonner: return true
        case .annuler: return false
        }
    }

    func changerDate(_ nouvelleDate: Date) {
        guard JourChantier.cle(pour: nouvelleDate, fuseau: projet.timeZoneIdentifier) != jour else { return }
        quitterEdition()
        date = nouvelleDate
    }

    func quitterEdition() {
        invaliderMeteo()
        charge = false
    }

    private func invaliderMeteo() {
        rechercheID = UUID()
        rechercheMeteo = false
    }

    func charger() async {
        charge = false
        invaliderMeteo()
        confirmation = nil
        erreur = nil
        do {
            entreprises = try entreprisesRepository.listerEntreprises()
            journal = try journaux.journal(projetID: projet.id, jour: jour)
            travaux = journal?.travaux ?? ""
            if let journal {
                presences = try journaux.listerPresences(journalID: journal.id).map {
                    PresenceBrouillon(entrepriseID: $0.entrepriseID, effectif: $0.effectif)
                }
            } else {
                presences = []
            }
            entrepriseID = nil
            effectif = 1
            appliquer(journal?.meteo)
            reference = edition
            charge = true
            if journal == nil { await recupererMeteo(preremplissage: true) }
        } catch {
            erreur = error.localizedDescription
        }
    }

    func recupererMeteo(remplacerManuelle: Bool = false, preremplissage: Bool = false) async {
        guard charge, !verrouille, !rechercheMeteo,
              remplacerManuelle || !meteoManuelleProtegee,
              let position = projet.position else { return }
        let jourDemande = jour
        let fuseau = projet.timeZoneIdentifier
        let id = UUID()
        rechercheID = id
        rechercheMeteo = true
        defer { if rechercheID == id { rechercheMeteo = false } }
        do {
            let meteo = try await meteoService.obtenir(position: position, jour: jourDemande, fuseau: fuseau)
            guard !Task.isCancelled, rechercheID == id, charge, !verrouille,
                  jour == jourDemande, projet.timeZoneIdentifier == fuseau, projet.position == position else { return }
            appliquer(meteo)
            if preremplissage { reference?.meteo = champsMeteo }
        } catch {
            guard !Task.isCancelled, rechercheID == id, jour == jourDemande else { return }
            erreur = ErreurService.meteoIndisponible.localizedDescription
        }
    }

    private func appliquer(_ meteo: MeteoSaisie?) {
        meteoOriginale = meteo
        temperature = meteo?.temperature.map { String($0) } ?? ""
        precipitations = meteo?.precipitations.map { String($0) } ?? ""
        conditions = meteo?.conditions ?? ""
    }

    func ajouterPresence() {
        guard let entrepriseID, !verrouille else { return }
        if let index = presences.firstIndex(where: { $0.entrepriseID == entrepriseID }) {
            presences[index].effectif = effectif
        } else {
            presences.append(PresenceBrouillon(entrepriseID: entrepriseID, effectif: effectif))
        }
    }

    func retirerPresence(_ id: UUID) {
        presences.removeAll { $0.entrepriseID == id }
    }

    @discardableResult
    func enregistrer() -> Bool {
        guard charge, !verrouille else { return false }
        invaliderMeteo()
        do {
            let saisie = try construireMeteo()
            journal = try journaux.enregistrerJournal(
                id: journal?.id,
                projetID: projet.id,
                jour: jour,
                brouillon: JournalBrouillon(travaux: travaux, meteo: saisie, presences: presences)
            )
            meteoOriginale = saisie
            reference = edition
            erreur = nil
            confirmation = "Brouillon enregistré"
            return true
        } catch {
            erreur = error.localizedDescription
            confirmation = nil
            return false
        }
    }

    func signer(_ dessin: PKDrawing) -> Bool {
        guard !verrouille, let journal, !dessin.strokes.isEmpty else { return false }
        guard enregistrer() else { return false }
        do {
            let reference = try fichiers.conserver(dessin.dataRepresentation(), extensionFichier: "signature")
            do {
                try journaux.signerJournal(id: journal.id, reference: reference)
            } catch {
                fichiers.supprimer(reference)
                throw error
            }
            confirmation = "Journal signé et verrouillé"
            return true
        } catch {
            erreur = error.localizedDescription
            return false
        }
    }

    private func construireMeteo() throws -> MeteoSaisie? {
        let temperature = try lireNombre(temperature, champ: "température")
        let precipitations = try lireNombre(precipitations, champ: "précipitations")
        let texte = conditions.trimmingCharacters(in: .whitespacesAndNewlines)
        guard temperature != nil || precipitations != nil || !texte.isEmpty else { return nil }
        let conditions = texte.isEmpty ? nil : texte
        if let original = meteoOriginale,
           original.temperature == temperature, original.precipitations == precipitations,
           original.conditions == conditions {
            return original
        }
        return MeteoSaisie(temperature: temperature, precipitations: precipitations, conditions: conditions,
                          source: .manuelle, modifieeManuellement: true)
    }

    private func lireNombre(_ saisie: String, champ: String) throws -> Double? {
        let valeur = saisie.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !valeur.isEmpty else { return nil }
        guard let nombre = Double(valeur), nombre.isFinite else { throw ChantierErreur.champInvalide(champ) }
        return nombre
    }
}

struct JournalProjetView: View {
    private enum Champ: Hashable { case temperature, precipitations, conditions, travaux }

    let modele: JournalViewModel
    let demanderDate: (Date) -> Void
    @State private var signatureOuverte = false
    @State private var dessin = PKDrawing()
    @State private var confirmerMeteo = false
    @State private var confirmerAnnulationSignature = false
    @FocusState private var champActif: Champ?

    var body: some View {
        @Bindable var modele = modele
        Form {
            Section {
                DatePicker("Jour du journal", selection: Binding(get: { modele.date }, set: demanderDate), displayedComponents: .date)
                    .accessibilityIdentifier("journalDateField")
                if modele.verrouille {
                    Label("Signé et verrouillé", systemImage: "lock.fill")
                        .foregroundStyle(.green)
                        .accessibilityIdentifier("signedJournalStatus")
                }
            }
            Group {
                Section("Météo") {
                    LabeledContent("Température (°C)") {
                        TextField("À renseigner", text: $modele.temperature)
                            .keyboardType(.numbersAndPunctuation)
                            .focused($champActif, equals: .temperature)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("journalTemperatureField")
                    }
                    LabeledContent("Précipitations (mm)") {
                        TextField("À renseigner", text: $modele.precipitations)
                            .keyboardType(.decimalPad)
                            .focused($champActif, equals: .precipitations)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("journalPrecipitationField")
                    }
                    LabeledContent("Conditions") {
                        TextField("À renseigner", text: $modele.conditions)
                            .focused($champActif, equals: .conditions)
                            .multilineTextAlignment(.trailing)
                    }
                    if modele.projet.position != nil && !modele.verrouille {
                        Button("Actualiser la météo", systemImage: "cloud.sun") {
                            if modele.meteoManuelleProtegee {
                                confirmerMeteo = true
                            } else {
                                Task { await modele.recupererMeteo() }
                            }
                        }
                        .disabled(modele.rechercheMeteo)
                    }
                    if modele.rechercheMeteo { ProgressView("Chargement de la météo") }
                }
                Section("Effectifs par entreprise") {
                    ForEach(modele.presences, id: \.entrepriseID) { presence in
                        HStack {
                            Text(modele.entreprises.first { $0.id == presence.entrepriseID }?.nom ?? "Entreprise")
                            Spacer()
                            Text("\(presence.effectif)").monospacedDigit()
                            if !modele.verrouille {
                                Button("Retirer", systemImage: "xmark.circle") { modele.retirerPresence(presence.entrepriseID) }
                                    .labelStyle(.iconOnly)
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                    if !modele.verrouille {
                        Picker("Entreprise", selection: $modele.entrepriseID) {
                            Text("Choisir").tag(UUID?.none)
                            ForEach(modele.entreprises, id: \.id) { Text($0.nom).tag(Optional($0.id)) }
                        }
                        .accessibilityIdentifier("attendanceCompanyPicker")
                        Stepper("Effectif : \(modele.effectif)", value: $modele.effectif, in: 0...9_999)
                        Button("Ajouter ou modifier l’effectif") { modele.ajouterPresence() }
                            .disabled(modele.entrepriseID == nil)
                            .accessibilityIdentifier("addAttendanceButton")
                    }
                }
                Section("Travaux réalisés") {
                    TextField("Décrire les interventions du jour…", text: $modele.travaux, axis: .vertical)
                        .lineLimit(3...8)
                        .focused($champActif, equals: .travaux)
                        .accessibilityIdentifier("journalWorksField")
                }
            }
            .disabled(modele.verrouille || !modele.charge)
            if let erreur = modele.erreur {
                Section { Text(erreur).foregroundStyle(.red) }
            }
            if let confirmation = modele.confirmation {
                Section { Label(confirmation, systemImage: "checkmark.circle") }
            }
            if !modele.verrouille && modele.charge {
                Section {
                    Button("Enregistrer le brouillon") {
                        champActif = nil
                        modele.enregistrer()
                    }
                        .accessibilityIdentifier("saveJournalButton")
                    if modele.journal != nil {
                        Button("Signer et verrouiller le journal", systemImage: "signature") {
                            dessin = PKDrawing()
                            signatureOuverte = true
                        }
                        .accessibilityIdentifier("signJournalButton")
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Terminé") { champActif = nil }
            }
        }
        .environment(\.timeZone, TimeZone(identifier: modele.projet.timeZoneIdentifier) ?? .gmt)
        .task(id: modele.jour) { await modele.charger() }
        .confirmationDialog("Remplacer la météo saisie ?", isPresented: $confirmerMeteo, titleVisibility: .visible) {
            Button("Remplacer par la météo automatique") {
                Task { await modele.recupererMeteo(remplacerManuelle: true) }
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Les valeurs actuelles seront remplacées si la recherche aboutit.")
        }
        .sheet(isPresented: $signatureOuverte) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Signez pour verrouiller ce journal. Son contenu deviendra immuable.")
                    ToileSignature(dessin: $dessin)
                        .frame(minHeight: 180)
                        .background(.white, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.gray.opacity(0.4)))
                    Button("Effacer", systemImage: "eraser") { dessin = PKDrawing() }
                    if let erreur = modele.erreur { Text(erreur).foregroundStyle(.red) }
                    Spacer()
                }
                .padding()
                .navigationTitle("Signature")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Annuler") {
                            if dessin.strokes.isEmpty { signatureOuverte = false }
                            else { confirmerAnnulationSignature = true }
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Signer") { if modele.signer(dessin) { signatureOuverte = false } }
                            .disabled(dessin.strokes.isEmpty)
                    }
                }
                .confirmationDialog("Abandonner le tracé ?", isPresented: $confirmerAnnulationSignature, titleVisibility: .visible) {
                    Button("Abandonner le tracé", role: .destructive) { signatureOuverte = false }
                    Button("Continuer à signer", role: .cancel) {}
                }
            }
            .interactiveDismissDisabled(!dessin.strokes.isEmpty)
        }
    }
}

private struct ToileSignature: UIViewRepresentable {
    @Binding var dessin: PKDrawing

    func makeCoordinator() -> Coordinateur { Coordinateur(dessin: $dessin) }

    func makeUIView(context: Context) -> PKCanvasView {
        let toile = PKCanvasView()
        toile.drawingPolicy = .anyInput
        toile.backgroundColor = .clear
        toile.tool = PKInkingTool(.pen, color: .black, width: 3)
        toile.delegate = context.coordinator
        return toile
    }

    func updateUIView(_ toile: PKCanvasView, context: Context) {
        if toile.drawing != dessin { toile.drawing = dessin }
    }

    final class Coordinateur: NSObject, PKCanvasViewDelegate {
        @Binding var dessin: PKDrawing
        init(dessin: Binding<PKDrawing>) { _dessin = dessin }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            if dessin != canvasView.drawing { dessin = canvasView.drawing }
        }
    }
}
