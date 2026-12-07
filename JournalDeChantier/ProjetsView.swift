import SwiftUI

enum SectionProjet: Hashable { case apercu, journal, deficiences }

struct ProjetsView: View {
    let projets: any ProjetRepository
    let entreprises: any EntrepriseRepository
    var section: SectionProjet = .apercu
    var projetID: UUID? = nil
    let detail: (Projet, Binding<SectionProjet>) -> AnyView
    @State private var liste: [Projet] = []
    @State private var erreur: String?
    @State private var creation = false
    @State private var gestionEntreprises = false
    @State private var selection: UUID?
    @State private var selectionInitialisee = false

    var body: some View {
        NavigationStack {
            Group {
                if liste.isEmpty {
                    ContentUnavailableView("Aucun projet", systemImage: "building.2", description: Text("Ajoutez un projet pour commencer."))
                } else {
                    List(liste, id: \.id) { projet in
                        NavigationLink(value: projet.id) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(projet.nom).font(.headline)
                                Text("\(projet.numero) · \(projet.client)").font(.subheadline).foregroundStyle(.secondary)
                                if !projet.adresse.isEmpty {
                                    Label(projet.adresse, systemImage: "mappin.and.ellipse").font(.caption).foregroundStyle(.secondary)
                                }
                            }.padding(.vertical, 5)
                        }
                    }
                }
            }
            .navigationTitle("Projets")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Entreprises", systemImage: "person.2") { gestionEntreprises = true }.accessibilityIdentifier("companiesButton")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Ajouter un projet", systemImage: "plus") { creation = true }.accessibilityIdentifier("addProjectButton")
                }
            }
            .navigationDestination(for: UUID.self) { id in
                ProjetDestination(id: id, section: section, repository: projets, detail: detail, rafraichir: charger)
            }
            .navigationDestination(item: $selection) { id in
                ProjetDestination(id: id, section: section, repository: projets, detail: detail, rafraichir: charger)
            }
            .sheet(isPresented: $creation) { FormulaireProjet(repository: projets, projet: nil) { _ in charger() } }
            .sheet(isPresented: $gestionEntreprises) { EntreprisesView(repository: entreprises) }
            .alert("Une erreur est survenue", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
                Button("OK", role: .cancel) { erreur = nil }
            } message: { Text(erreur ?? "") }
            .onAppear {
                charger()
                if !selectionInitialisee {
                    selection = projetID
                    selectionInitialisee = true
                }
            }
        }
        .tint(Color(red: 37 / 255, green: 99 / 255, blue: 235 / 255))
    }

    private func charger() {
        do { liste = try projets.listerProjets() } catch { erreur = error.localizedDescription }
    }
}

private struct ProjetDestination: View {
    let id: UUID
    let section: SectionProjet
    let repository: any ProjetRepository
    let detail: (Projet, Binding<SectionProjet>) -> AnyView
    let rafraichir: () -> Void
    @State private var projet: Projet?
    @State private var modification = false
    @State private var erreur: String?
    @State private var sectionChoisie: SectionProjet?

    var body: some View {
        Group {
            if let projet {
                let selection = Binding(get: { sectionChoisie ?? section }, set: { sectionChoisie = $0 })
                detail(projet, selection)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                    Picker("Section", selection: selection) {
                        Text("Aperçu").tag(SectionProjet.apercu)
                        Text("Journal").tag(SectionProjet.journal)
                        Text("Déficiences").tag(SectionProjet.deficiences)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("projectSectionPicker")
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.bar)
                    }
                    .navigationTitle(projet.nom)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Modifier le projet", systemImage: "pencil") { modification = true }.accessibilityIdentifier("editProjectButton")
                        }
                    }
                    .sheet(isPresented: $modification) {
                        FormulaireProjet(repository: repository, projet: projet) { _ in charger(); rafraichir() }
                    }
            } else {
                ContentUnavailableView("Projet introuvable", systemImage: "building.2")
            }
        }
        .onAppear(perform: charger)
        .alert("Une erreur est survenue", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
            Button("OK", role: .cancel) { erreur = nil }
        } message: { Text(erreur ?? "") }
    }
    private func charger() { do { projet = try repository.projet(id: id) } catch { erreur = error.localizedDescription } }
}

private struct FormulaireProjet: View {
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
        self.repository = repository; self.projet = projet; self.apresSauvegarde = apresSauvegarde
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
                    TextField("Numéro", text: $numero).accessibilityIdentifier("projectNumberField")
                    TextField("Nom", text: $nom).accessibilityIdentifier("projectNameField")
                    TextField("Client", text: $client).accessibilityIdentifier("projectClientField")
                    TextField("Adresse", text: $adresse).accessibilityIdentifier("projectAddressField")
                }
                Section("Position du chantier") {
                    Button(position == nil ? "Choisir sur la carte" : "Modifier la position") { carte = true }
                        .accessibilityIdentifier("chooseProjectLocationButton")
                    if let position { Text("\(position.latitude), \(position.longitude)").font(.caption).foregroundStyle(.secondary) }
                }
                Section {
                    Picker("Fuseau horaire", selection: $fuseau) {
                        ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { zone in Text(zone).tag(zone) }
                    }
                    Button("Utiliser le fuseau de l’appareil") { fuseau = TimeZone.current.identifier }
                } header: { Text("Fuseau horaire") } footer: { Text("Les journées du journal utilisent ce fuseau horaire.") }
                Section("Seuils d’intempéries") {
                    valeur("Précipitations (mm)", $seuilPluie)
                    valeur("Température basse (°C)", $seuilFroid)
                    valeur("Température haute (°C)", $seuilChaleur)
                }
            }
            .navigationTitle(projet == nil ? "Nouveau projet" : "Modifier le projet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: sauvegarder).accessibilityIdentifier("saveProjectButton") }
            }
            .sheet(isPresented: $carte) { PositionPicker(position: $position) }
            .alert("Enregistrement impossible", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
                Button("OK", role: .cancel) { erreur = nil }
            } message: { Text(erreur ?? "") }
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
            let brouillon = ProjetBrouillon(numero: numero, nom: nom, client: client, adresse: adresse,
                                            position: position, timeZoneIdentifier: fuseau,
                                            seuilPluieMM: seuilPluie, seuilFroidC: seuilFroid, seuilChaleurC: seuilChaleur)
            let sauvegarde = try repository.enregistrerProjet(id: projet?.id, brouillon: brouillon)
            apresSauvegarde(sauvegarde); dismiss()
        } catch { erreur = error.localizedDescription }
    }
}

private struct EntreprisesView: View {
    let repository: any EntrepriseRepository
    @Environment(\.dismiss) private var dismiss
    @State private var liste: [Entreprise] = []
    @State private var creation = false
    @State private var entrepriseModifiee: Entreprise?
    @State private var erreur: String?
    var body: some View {
        NavigationStack {
            Group {
                if liste.isEmpty {
                    ContentUnavailableView("Aucune entreprise", systemImage: "person.2", description: Text("Ajoutez une entreprise au répertoire."))
                } else {
                    List(liste, id: \.id) { entreprise in
                        Button { entrepriseModifiee = entreprise } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entreprise.nom).font(.headline).foregroundStyle(.primary)
                                Text(entreprise.corpsMetier).font(.subheadline).foregroundStyle(.secondary)
                                if !entreprise.contact.isEmpty { Text(entreprise.contact).font(.caption).foregroundStyle(.secondary) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Entreprises")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { Button("Ajouter une entreprise", systemImage: "plus") { creation = true }.accessibilityIdentifier("addCompanyButton") }
            }
            .sheet(isPresented: $creation) { FormulaireEntreprise(repository: repository, entreprise: nil, apresSauvegarde: charger) }
            .sheet(item: $entrepriseModifiee) { entreprise in FormulaireEntreprise(repository: repository, entreprise: entreprise, apresSauvegarde: charger) }
            .onAppear(perform: charger)
            .alert("Une erreur est survenue", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
                Button("OK", role: .cancel) { erreur = nil }
            } message: { Text(erreur ?? "") }
        }
    }
    private func charger() { do { liste = try repository.listerEntreprises() } catch { erreur = error.localizedDescription } }
}

private struct FormulaireEntreprise: View {
    let repository: any EntrepriseRepository
    let entreprise: Entreprise?
    let apresSauvegarde: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var nom: String
    @State private var corpsMetier: String
    @State private var contact: String
    @State private var erreur: String?
    init(repository: any EntrepriseRepository, entreprise: Entreprise?, apresSauvegarde: @escaping () -> Void) {
        self.repository = repository; self.entreprise = entreprise; self.apresSauvegarde = apresSauvegarde
        _nom = State(initialValue: entreprise?.nom ?? "")
        _corpsMetier = State(initialValue: entreprise?.corpsMetier ?? "")
        _contact = State(initialValue: entreprise?.contact ?? "")
    }
    var body: some View {
        NavigationStack {
            Form {
                TextField("Nom", text: $nom).accessibilityIdentifier("companyNameField")
                TextField("Corps de métier", text: $corpsMetier).accessibilityIdentifier("companyTradeField")
                TextField("Contact", text: $contact).accessibilityIdentifier("companyContactField")
            }
            .navigationTitle(entreprise == nil ? "Nouvelle entreprise" : "Modifier l’entreprise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: sauvegarder).accessibilityIdentifier("saveCompanyButton") }
            }
            .alert("Enregistrement impossible", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
                Button("OK", role: .cancel) { erreur = nil }
            } message: { Text(erreur ?? "") }
        }
    }
    private func sauvegarder() {
        do {
            let brouillon = EntrepriseBrouillon(nom: nom, corpsMetier: corpsMetier, contact: contact)
            try repository.enregistrerEntreprise(id: entreprise?.id, brouillon: brouillon)
            apresSauvegarde(); dismiss()
        } catch { erreur = error.localizedDescription }
    }
}
