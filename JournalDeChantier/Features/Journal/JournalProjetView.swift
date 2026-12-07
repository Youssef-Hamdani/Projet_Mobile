import SwiftUI

struct JournalProjetView: View {
    fileprivate enum Champ: Hashable {
        case temperature, precipitations, conditions, travaux
    }

    let modele: JournalViewModel
    let actif: Bool
    let demanderDate: (Date) -> Void
    @State private var signatureOuverte = false
    @FocusState private var champActif: Champ?

    var body: some View {
        // Les champs modifient le brouillon du ViewModel observable par des liaisons SwiftUI.
        @Bindable var modele = modele
        Form {
            Section {
                DatePicker(
                    "Jour du journal",
                    selection: Binding(get: { modele.date }, set: demanderDate),
                    displayedComponents: .date
                )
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
                            Text(
                                modele.entreprises.first { $0.id == presence.entrepriseID }?.nom
                                    ?? "Entreprise"
                            )
                            Spacer()
                            Text("\(presence.effectif)")
                                .monospacedDigit()
                            if !modele.verrouille {
                                Button("Retirer", systemImage: "xmark.circle") {
                                    modele.retirerPresence(presence.entrepriseID)
                                }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                    if !modele.verrouille {
                        Picker("Entreprise", selection: $modele.entrepriseID) {
                            Text("Choisir")
                                .tag(UUID?.none)
                            ForEach(modele.entreprises, id: \.id) {
                                Text($0.nom)
                                    .tag(Optional($0.id))
                            }
                        }
                        .accessibilityIdentifier("attendanceCompanyPicker")
                        Stepper("Effectif : \(modele.effectif)", value: $modele.effectif, in: 0...9_999)
                        Button("Ajouter ou modifier l’effectif") {
                            modele.ajouterPresence()
                        }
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
                Section {
                    Text(erreur)
                        .foregroundStyle(.red)
                }
            }
            if let confirmation = modele.confirmation {
                Section {
                    Label(confirmation, systemImage: "checkmark.circle")
                }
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
                Button("Terminé") {
                    champActif = nil
                }
            }
        }
        .environment(\.timeZone, TimeZone(identifier: modele.projet.timeZoneIdentifier) ?? .gmt)
        .task(id: actif ? modele.jour : nil) {
            if actif {
                await modele.charger()
            }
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
                Text(modele.conditions)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 18) {
                    temperature
                    precipitations
                }
                VStack(alignment: .leading, spacing: 4) {
                    temperature
                    precipitations
                }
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
                .confirmationDialog(
                    "Remplacer la météo saisie ?",
                    isPresented: $confirmerMeteo,
                    titleVisibility: .visible
                ) {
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
            .accessibilityLabel(
                modele.temperature.isEmpty
                    ? "Température non renseignée" : "Température : \(modele.temperature) degrés Celsius"
            )
    }

    private var precipitations: some View {
        Label(
            modele.precipitations.isEmpty ? "Pluie : —" : "\(modele.precipitations) mm",
            systemImage: "drop"
        )
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .accessibilityLabel(
            modele.precipitations.isEmpty
                ? "Précipitations non renseignées" : "Précipitations : \(modele.precipitations) millimètres"
        )
    }
}

private struct ActualisationMeteoView: View {
    let enCours: Bool
    let etat: JournalViewModel.EtatMeteo
    let actualiser: () -> Void
    @State private var afficherProgression = false
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    private var message: String {
        if enCours && afficherProgression {
            return "Recherche en cours…"
        }
        switch etat {
        case .repos:
            return "Source Open-Meteo"
        case .actualisee:
            return "Météo actualisée"
        case .indisponible:
            return "Météo indisponible. Saisie manuelle possible."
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
                    if enCours && afficherProgression {
                        ProgressView()
                            .controlSize(.small)
                    }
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
            guard enCours else {
                return
            }
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled {
                afficherProgression = true
            }
        }
    }
}
