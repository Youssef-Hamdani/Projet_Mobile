import SwiftUI

struct FormulaireProjet: View {
    let repository: any ProjetRepository
    let projet: Projet?
    let apresSauvegarde: (Projet) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var numero: String
    @State private var nom: String
    @State private var client: String
    @State private var adresse: String
    @State private var position: PositionChantier?
    @State private var fuseau: String
    @State private var seuilPluie: Double
    @State private var seuilFroid: Double
    @State private var seuilChaleur: Double
    @State private var carte = false
    @State private var erreur: String?

    init(repository: any ProjetRepository, projet: Projet?, apresSauvegarde: @escaping (Projet) -> Void) {
        self.repository = repository
        self.projet = projet
        self.apresSauvegarde = apresSauvegarde

        // Initialiser une saisie locale pour que l’annulation laisse le projet sauvegardé intact.
        _numero = State(initialValue: projet?.numero ?? "")
        _nom = State(initialValue: projet?.nom ?? "")
        _client = State(initialValue: projet?.client ?? "")
        _adresse = State(initialValue: projet?.adresse ?? "")
        _position = State(initialValue: projet?.position)
        _fuseau = State(initialValue: projet?.timeZoneIdentifier ?? "America/Toronto")
        let defauts = ProjetBrouillon()
        _seuilPluie = State(initialValue: projet?.seuilPluieMM ?? defauts.seuilPluieMM)
        _seuilFroid = State(initialValue: projet?.seuilFroidC ?? defauts.seuilFroidC)
        _seuilChaleur = State(initialValue: projet?.seuilChaleurC ?? defauts.seuilChaleurC)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Informations du projet") {
                    TextField("Numéro", text: $numero)
                        .accessibilityIdentifier("projectNumberField")
                    TextField("Nom", text: $nom)
                        .accessibilityIdentifier("projectNameField")
                    TextField("Client", text: $client)
                        .accessibilityIdentifier("projectClientField")
                    TextField("Adresse", text: $adresse)
                        .accessibilityIdentifier("projectAddressField")
                }
                Section("Position du chantier") {
                    Button(position == nil ? "Choisir sur la carte" : "Modifier la position") {
                        carte = true
                    }
                    .accessibilityIdentifier("chooseProjectLocationButton")
                    if let position {
                        LibellePositionChantier(position: position)
                            .font(.subheadline)
                    }
                }
                Section {
                    Picker("Fuseau horaire", selection: $fuseau) {
                        ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { identifiantFuseau in
                            Text(identifiantFuseau)
                                .tag(identifiantFuseau)
                        }
                    }
                    Button("Utiliser le fuseau de l’appareil") {
                        fuseau = TimeZone.current.identifier
                    }
                } header: {
                    Text("Fuseau horaire")
                } footer: {
                    Text("Les journées du journal utilisent ce fuseau horaire.")
                }
                Section("Seuils d’intempéries") {
                    valeur("Précipitations (mm)", $seuilPluie)
                    valeur("Température basse (°C)", $seuilFroid)
                    valeur("Température haute (°C)", $seuilChaleur)
                }
            }
            .navigationTitle(projet == nil ? "Nouveau projet" : "Modifier le projet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: sauvegarder)
                        .accessibilityIdentifier("saveProjectButton")
                }
            }
            .sheet(isPresented: $carte) {
                PositionPicker(position: $position)
            }
            .alert(
                "Enregistrement impossible",
                isPresented: Binding(
                    get: { erreur != nil },
                    set: {
                        if !$0 {
                            erreur = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {
                    erreur = nil
                }
            } message: {
                Text(erreur ?? "")
            }
        }
    }

    private func valeur(_ titre: String, _ valeur: Binding<Double>) -> some View {
        LabeledContent(titre) {
            TextField(titre, value: valeur, format: .number)
                .keyboardType(.numbersAndPunctuation)
                .multilineTextAlignment(.trailing)
        }
    }

    private func sauvegarder() {
        do {
            let brouillon = ProjetBrouillon(
                numero: numero,
                nom: nom,
                client: client,
                adresse: adresse,
                position: position,
                timeZoneIdentifier: fuseau,
                seuilPluieMM: seuilPluie,
                seuilFroidC: seuilFroid,
                seuilChaleurC: seuilChaleur
            )
            let sauvegarde = try repository.enregistrerProjet(id: projet?.id, brouillon: brouillon)
            apresSauvegarde(sauvegarde)
            dismiss()
        } catch {
            erreur = error.localizedDescription
        }
    }
}
