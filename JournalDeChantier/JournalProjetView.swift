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
    enum EtatMeteo { case repos, actualisee, indisponible }
    private(set) var etatMeteo = EtatMeteo.repos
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
        etatMeteo = .repos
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
            etatMeteo = .actualisee
        } catch {
            guard !Task.isCancelled, rechercheID == id, jour == jourDemande else { return }
            etatMeteo = .indisponible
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
    fileprivate enum Champ: Hashable { case temperature, precipitations, conditions, travaux }

    let modele: JournalViewModel
    let actif: Bool
    let demanderDate: (Date) -> Void
    @State private var signatureOuverte = false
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
                Section("Météo du chantier") {
                    MeteoJournalView(modele: modele, champActif: $champActif)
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
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("saveJournalButton")
                    if modele.journal != nil {
                        Button("Signer et verrouiller le journal", systemImage: "signature") {
                            champActif = nil
                            signatureOuverte = true
                        }
                        .accessibilityIdentifier("signJournalButton")
                    }
                }
            }
        }
        .contentMargins(.top, 56, for: .scrollContent)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Terminé") { champActif = nil }
            }
        }
        .environment(\.timeZone, TimeZone(identifier: modele.projet.timeZoneIdentifier) ?? .gmt)
        .task(id: actif ? modele.jour : nil) {
            if actif { await modele.charger() }
        }
        .sheet(isPresented: $signatureOuverte) {
            SignatureJournalView(modele: modele)
        }
    }
}

private struct MeteoJournalView: View {
    @Bindable var modele: JournalViewModel
    let champActif: FocusState<JournalProjetView.Champ?>.Binding
    @State private var modification = false
    @State private var confirmerMeteo = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !modele.conditions.isEmpty {
                Text(modele.conditions).font(.subheadline).foregroundStyle(.secondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 18) { temperature; precipitations }
                VStack(alignment: .leading, spacing: 4) { temperature; precipitations }
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.vertical, 8)
        .accessibilityIdentifier("journalWeatherSummary")

        if !modele.verrouille {
            DisclosureGroup("Modifier la météo", isExpanded: $modification) {
                LabeledContent("Température (°C)") {
                    TextField("—", text: $modele.temperature)
                        .keyboardType(.numbersAndPunctuation)
                        .focused(champActif, equals: .temperature)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("journalTemperatureField")
                }
                LabeledContent("Précipitations (mm)") {
                    TextField("—", text: $modele.precipitations)
                        .keyboardType(.decimalPad)
                        .focused(champActif, equals: .precipitations)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("journalPrecipitationField")
                }
                LabeledContent("Conditions") {
                    TextField("À renseigner", text: $modele.conditions)
                        .focused(champActif, equals: .conditions)
                        .multilineTextAlignment(.trailing)
                }
            }
            if modele.projet.position != nil {
                ActualisationMeteoView(enCours: modele.rechercheMeteo, etat: modele.etatMeteo) {
                    if modele.meteoManuelleProtegee {
                        confirmerMeteo = true
                    } else {
                        Task { await modele.recupererMeteo() }
                    }
                }
                .confirmationDialog("Remplacer la météo saisie ?", isPresented: $confirmerMeteo, titleVisibility: .visible) {
                    Button("Remplacer par la météo automatique") {
                        Task { await modele.recupererMeteo(remplacerManuelle: true) }
                    }
                    Button("Annuler", role: .cancel) {}
                } message: {
                    Text("Les valeurs actuelles seront remplacées si la recherche aboutit.")
                }
            }
        }
    }

    private var temperature: some View {
        Text(modele.temperature.isEmpty ? "— °C" : "\(modele.temperature) °C")
            .font(.largeTitle.weight(.semibold))
            .monospacedDigit()
            .accessibilityLabel(modele.temperature.isEmpty ? "Température non renseignée" : "Température : \(modele.temperature) degrés Celsius")
    }

    private var precipitations: some View {
        Label(modele.precipitations.isEmpty ? "Pluie : —" : "\(modele.precipitations) mm", systemImage: "drop")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityLabel(modele.precipitations.isEmpty ? "Précipitations non renseignées" : "Précipitations : \(modele.precipitations) millimètres")
    }
}

private struct ActualisationMeteoView: View {
    let enCours: Bool
    let etat: JournalViewModel.EtatMeteo
    let actualiser: () -> Void
    @State private var afficherProgression = false
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    private var message: String {
        if enCours && afficherProgression { return "Recherche en cours…" }
        switch etat {
        case .repos: return "Source Open-Meteo"
        case .actualisee: return "Météo actualisée"
        case .indisponible: return "Météo indisponible. Saisie manuelle possible."
        }
    }

    var body: some View {
        Button(action: actualiser) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Actualiser la météo")
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .contentTransition(.opacity)
                        .animation(mouvementReduit ? nil : .easeOut(duration: 0.18), value: message)
                        .accessibilityIdentifier("weatherRefreshStatus")
                }
                Spacer()
                ZStack {
                    Image(systemName: etat == .actualisee ? "checkmark.circle" : "arrow.clockwise")
                        .opacity(enCours && afficherProgression ? 0 : 1)
                    if enCours && afficherProgression { ProgressView().controlSize(.small) }
                }
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .disabled(enCours)
        .accessibilityIdentifier("refreshWeatherButton")
        .task(id: enCours) {
            afficherProgression = false
            guard enCours else { return }
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled { afficherProgression = true }
        }
    }
}

private struct SignatureJournalView: View {
    let modele: JournalViewModel
    @Environment(\.dismiss) private var fermer
    @State private var toile = PKCanvasView()
    @State private var aTrace = false
    @State private var confirmerAnnulation = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Signez avec votre doigt dans la zone blanche.")
                    .font(.headline)
                ToileSignature(toile: toile) { trace in
                    if aTrace != trace { aTrace = trace }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.secondary.opacity(0.35))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                Button("Effacer le tracé", systemImage: "eraser") {
                    toile.drawing = PKDrawing()
                    aTrace = false
                }
                .disabled(!aTrace)
                .accessibilityIdentifier("clearSignatureButton")
                Text("Une fois signé, le journal ne pourra plus être modifié.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let erreur = modele.erreur { Text(erreur).foregroundStyle(.red) }
                Spacer(minLength: 0)
            }
            .padding()
            .navigationTitle("Signature")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        if aTrace { confirmerAnnulation = true }
                        else { fermer() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Signer") { if modele.signer(toile.drawing) { fermer() } }
                        .disabled(!aTrace)
                        .accessibilityIdentifier("confirmSignatureButton")
                }
            }
            .confirmationDialog("Abandonner le tracé ?", isPresented: $confirmerAnnulation, titleVisibility: .visible) {
                Button("Abandonner le tracé", role: .destructive) { fermer() }
                Button("Continuer à signer", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled(aTrace)
    }
}

private struct ToileSignature: UIViewRepresentable {
    let toile: PKCanvasView
    let traceChange: (Bool) -> Void

    func makeCoordinator() -> Coordinateur { Coordinateur(traceChange: traceChange) }

    func makeUIView(context: Context) -> PKCanvasView {
        toile.overrideUserInterfaceStyle = .light
        toile.drawingPolicy = .anyInput
        toile.backgroundColor = .white
        toile.isScrollEnabled = false
        toile.bounces = false
        toile.tool = PKInkingTool(.pen, color: .black, width: 3)
        toile.isAccessibilityElement = true
        toile.accessibilityIdentifier = "signatureCanvas"
        toile.accessibilityLabel = "Zone de signature"
        toile.delegate = context.coordinator
        return toile
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        context.coordinator.traceChange = traceChange
    }

    final class Coordinateur: NSObject, PKCanvasViewDelegate {
        var traceChange: (Bool) -> Void
        init(traceChange: @escaping (Bool) -> Void) { self.traceChange = traceChange }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            traceChange(!canvasView.drawing.strokes.isEmpty)
        }
    }
}
