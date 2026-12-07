import SwiftUI
import PhotosUI
import UIKit

struct DeficiencesProjetView: View {
    let projet: Projet
    let deficiences: any DeficienceRepository
    let entreprises: any EntrepriseRepository
    let fichiers: FichiersChantier
    let maintenant: Date
    let modeDemo: Bool

    @State private var liste: [Deficience] = []
    @State private var compagnies: [Entreprise] = []
    @State private var recherche = ""
    @State private var statut: StatutDeficience?
    @State private var gravite: GraviteDeficience?
    @State private var entrepriseID: UUID?
    @State private var retardSeulement = false
    @State private var filtresOuverts = false
    @State private var creation = false
    @State private var erreur: String?

    private var resultats: [Deficience] {
        liste.filter { item in
            let nom = compagnies.first(where: { $0.id == item.entrepriseID })?.nom ?? ""
            let texte = [item.numeroAffiche, item.titre, item.details, nom].joined(separator: " ")
            return (recherche.isEmpty || texte.localizedStandardContains(recherche))
                && (statut == nil || item.statut == statut)
                && (gravite == nil || item.gravite == gravite)
                && (entrepriseID == nil || item.entrepriseID == entrepriseID)
                && (!retardSeulement || item.estEnRetard(a: maintenant, fuseau: projet.timeZoneIdentifier))
        }
    }

    var body: some View {
        List {
            Section {
                Button("Ajouter une déficience", systemImage: "plus.circle") { creation = true }
                    .accessibilityIdentifier("addDeficiencyButton")
                TextField("Rechercher une déficience", text: $recherche)
                    .accessibilityIdentifier("searchDeficienciesField")
                DisclosureGroup(isExpanded: $filtresOuverts) {
                    Picker("Statut", selection: $statut) {
                        Text("Tous").tag(StatutDeficience?.none)
                        ForEach(StatutDeficience.allCases, id: \.self) { Text(libelle($0)).tag(Optional($0)) }
                    }
                    Picker("Gravité", selection: $gravite) {
                        Text("Toutes").tag(GraviteDeficience?.none)
                        ForEach(GraviteDeficience.allCases, id: \.self) { Text(libelle($0)).tag(Optional($0)) }
                    }
                    Picker("Entreprise", selection: $entrepriseID) {
                        Text("Toutes").tag(UUID?.none)
                        ForEach(compagnies, id: \.id) { Text($0.nom).tag(Optional($0.id)) }
                    }
                    Toggle("En retard seulement", isOn: $retardSeulement)
                } label: {
                    Label("Filtres", systemImage: "line.3.horizontal.decrease")
                }
            }
            Section("Déficiences (\(resultats.count))") {
                if resultats.isEmpty {
                    Text(liste.isEmpty ? "Aucune déficience pour ce projet." : "Aucun résultat pour ces filtres.")
                        .foregroundStyle(.secondary)
                }
                ForEach(resultats, id: \.id) { item in
                    NavigationLink {
                        DetailDeficience(projet: projet, id: item.id, repository: deficiences, compagnies: compagnies, fichiers: fichiers, maintenant: maintenant, actualiserListe: charger)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(item.numeroAffiche) · \(item.titre)").font(.headline)
                            Text("\(libelle(item.statut)) · \(libelle(item.gravite)) · \(nomEntreprise(item.entrepriseID))")
                                .font(.subheadline).foregroundStyle(.secondary)
                            if item.estEnRetard(a: maintenant, fuseau: projet.timeZoneIdentifier) {
                                Label("En retard", systemImage: "clock.badge.exclamationmark").font(.caption).foregroundStyle(.red)
                            }
                        }.padding(.vertical, 4)
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $creation) {
            FormulaireDeficience(projet: projet, repository: deficiences, compagnies: compagnies, fichiers: fichiers, maintenant: maintenant, modeDemo: modeDemo, apresSauvegarde: charger)
        }
        .onAppear(perform: charger)
        .alert("Chargement impossible", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
            Button("OK", role: .cancel) { erreur = nil }
        } message: { Text(erreur ?? "") }
    }

    private func nomEntreprise(_ id: UUID) -> String { compagnies.first(where: { $0.id == id })?.nom ?? "Entreprise introuvable" }
    private func charger() {
        do { liste = try deficiences.listerDeficiences(projetID: projet.id); compagnies = try entreprises.listerEntreprises() }
        catch { erreur = error.localizedDescription }
    }
}

private func libelle(_ statut: StatutDeficience) -> String {
    switch statut { case .ouverte: "Ouverte"; case .corrigee: "Corrigée"; case .verifiee: "Vérifiée" }
}
private func libelle(_ gravite: GraviteDeficience) -> String {
    switch gravite { case .mineure: "Mineure"; case .majeure: "Majeure"; case .critique: "Critique" }
}

private struct DetailDeficience: View {
    let projet: Projet
    let id: UUID
    let repository: any DeficienceRepository
    let compagnies: [Entreprise]
    let fichiers: FichiersChantier
    let maintenant: Date
    let actualiserListe: () -> Void
    @Environment(\.dismiss) private var fermer
    @State private var item: Deficience?
    @State private var erreur: String?
    @State private var confirmeSuppression = false

    var body: some View {
        Group {
            if let item {
                List {
                    Section("État") {
                        LabeledContent("Statut", value: libelle(item.statut))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Statut")
                            .accessibilityValue(libelle(item.statut))
                            .accessibilityIdentifier("deficiencyStatus")
                        LabeledContent("Gravité", value: libelle(item.gravite))
                        if item.estEnRetard(a: maintenant, fuseau: projet.timeZoneIdentifier) { Text("En retard").foregroundStyle(.red) }
                        if let prochain = item.statut.suivant {
                            Button(prochain == .corrigee ? "Marquer corrigée" : "Marquer vérifiée") { avancer(vers: prochain) }
                                .accessibilityIdentifier("advanceDeficiencyStatusButton")
                        }
                    }
                    Section("Détails") {
                        Text(item.details)
                        LabeledContent("Entreprise", value: compagnies.first(where: { $0.id == item.entrepriseID })?.nom ?? "Entreprise introuvable")
                        LabeledContent("Échéance") { Text(item.echeance, format: .dateTime.day().month().year()).environment(\.timeZone, fuseau) }
                        LibellePositionChantier(position: PositionChantier(latitude: item.latitude, longitude: item.longitude))
                    }
                    Section("Photos") {
                        ForEach(item.photoReferences, id: \.self) { reference in
                            if let image = UIImage(contentsOfFile: fichiers.url(reference).path) {
                                Image(uiImage: image).resizable().scaledToFit().accessibilityLabel("Photo de la déficience")
                                    .accessibilityIdentifier("deficiencyPhoto")
                            } else { Text("Photo indisponible").foregroundStyle(.secondary) }
                        }
                    }
                    Section {
                        Button("Supprimer la déficience", role: .destructive) { confirmeSuppression = true }
                            .accessibilityIdentifier("deleteDeficiencyButton")
                    }
                }.navigationTitle("\(item.numeroAffiche) · \(item.titre)").navigationBarTitleDisplayMode(.inline)
            } else { ContentUnavailableView("Déficience introuvable", systemImage: "exclamationmark.circle") }
        }
        .onAppear(perform: charger)
        .alert("Une erreur est survenue", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
            Button("OK", role: .cancel) { erreur = nil }
        } message: { Text(erreur ?? "") }
        .confirmationDialog("Supprimer la déficience ?", isPresented: $confirmeSuppression, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                do {
                    try repository.supprimerDeficience(id: id)
                    actualiserListe()
                    fermer()
                } catch {
                    erreur = error.localizedDescription
                }
            }
        } message: {
            Text("Son numéro ne sera pas réutilisé.")
        }
    }
    private var fuseau: TimeZone { TimeZone(identifier: projet.timeZoneIdentifier) ?? .current }
    private func charger() {
        do { item = try repository.listerDeficiences(projetID: projet.id).first { $0.id == id } }
        catch { erreur = error.localizedDescription }
    }
    private func avancer(vers prochain: StatutDeficience) {
        do { try repository.transitionDeficience(id: id, vers: prochain); charger(); actualiserListe() }
        catch { erreur = error.localizedDescription; charger() }
    }
}

private struct FormulaireDeficience: View {
    let projet: Projet
    let repository: any DeficienceRepository
    let compagnies: [Entreprise]
    let fichiers: FichiersChantier
    let maintenant: Date
    let modeDemo: Bool
    let apresSauvegarde: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var titre = ""
    @State private var details = ""
    @State private var gravite: GraviteDeficience = .mineure
    @State private var entrepriseID: UUID?
    @State private var echeance: Date
    @State private var photoSelectionnee: PhotosPickerItem?
    @State private var photo: Data?
    @State private var chargementPhoto = false
    @State private var position: PositionChantier?
    @State private var carte = false
    @State private var erreur: String?

    init(projet: Projet, repository: any DeficienceRepository, compagnies: [Entreprise], fichiers: FichiersChantier, maintenant: Date, modeDemo: Bool, apresSauvegarde: @escaping () -> Void) {
        self.projet = projet; self.repository = repository; self.compagnies = compagnies; self.fichiers = fichiers
        self.maintenant = maintenant; self.modeDemo = modeDemo; self.apresSauvegarde = apresSauvegarde
        _echeance = State(initialValue: maintenant)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Déficience") {
                    TextField("Titre", text: $titre).accessibilityIdentifier("deficiencyTitleField")
                    TextField("Description", text: $details, axis: .vertical).lineLimit(3...8).accessibilityIdentifier("deficiencyDescriptionField")
                    Picker("Gravité", selection: $gravite) {
                        ForEach(GraviteDeficience.allCases, id: \.self) { Text(libelle($0)).tag($0) }
                    }
                    Picker("Entreprise responsable", selection: $entrepriseID) {
                        Text("Choisir une entreprise").tag(UUID?.none)
                        ForEach(compagnies, id: \.id) { Text($0.nom).tag(Optional($0.id)) }
                    }.accessibilityIdentifier("deficiencyCompanyPicker")
                    if compagnies.isEmpty { Text("Ajoutez d’abord une entreprise au répertoire.").font(.footnote).foregroundStyle(.secondary) }
                    DatePicker("Échéance", selection: $echeance, displayedComponents: .date)
                        .environment(\.timeZone, TimeZone(identifier: projet.timeZoneIdentifier) ?? .current)
                }
                Section("Photo obligatoire") {
                    PhotosPicker(selection: $photoSelectionnee, matching: .images) {
                        Label(photo == nil ? "Choisir une photo" : "Remplacer la photo", systemImage: "photo")
                    }
                    if chargementPhoto { ProgressView("Chargement de la photo") }
                    if let photo, let image = UIImage(data: photo) {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 200).accessibilityLabel("Photo sélectionnée")
                    }
                    #if DEBUG
                    if modeDemo {
                        Button("Utiliser une photo de démonstration") { photoSelectionnee = nil; photo = photoDemo() }
                            .accessibilityIdentifier("demoPhotoButton")
                    }
                    #endif
                }
                Section("Position obligatoire") {
                    Button(position == nil ? "Choisir sur la carte" : "Modifier la position") { carte = true }
                    if let position { LibellePositionChantier(position: position).font(.subheadline) }
                    #if DEBUG
                    if modeDemo {
                        Button("Utiliser une position de démonstration") { position = projet.position ?? PositionChantier(latitude: 45.5019, longitude: -73.5674) }
                            .accessibilityIdentifier("demoLocationButton")
                    }
                    #endif
                }
            }
            .navigationTitle("Nouvelle déficience").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: sauvegarder).disabled(chargementPhoto).accessibilityIdentifier("saveDeficiencyButton")
                }
            }
            .sheet(isPresented: $carte) { PositionPicker(position: $position) }
            .task(id: photoSelectionnee) {
                guard let selection = photoSelectionnee else { chargementPhoto = false; return }
                chargementPhoto = true
                do {
                    let data = try await selection.loadTransferable(type: Data.self)
                    guard !Task.isCancelled else { return }
                    guard let data, let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.85) else {
                        throw ChantierErreur.champInvalide("photo")
                    }
                    photo = jpeg
                } catch { if !Task.isCancelled { erreur = error.localizedDescription } }
                if !Task.isCancelled { chargementPhoto = false }
            }
            .alert("Enregistrement impossible", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
                Button("OK", role: .cancel) { erreur = nil }
            } message: { Text(erreur ?? "") }
        }
    }
    private func sauvegarder() {
        guard let entrepriseID else { erreur = "Choisissez une entreprise responsable."; return }
        guard let photo else { erreur = "Choisissez une photo."; return }
        guard let position else { erreur = "Choisissez une position."; return }
        var reference: String?
        do {
            let fichier = try fichiers.conserver(photo, extensionFichier: "jpg")
            reference = fichier
            let brouillon = DeficienceBrouillon(titre: titre, details: details, gravite: gravite, entrepriseID: entrepriseID, echeance: echeance, photoReferences: [fichier], position: position)
            try repository.creerDeficience(projetID: projet.id, brouillon: brouillon)
            apresSauvegarde(); dismiss()
        } catch {
            if let reference { fichiers.supprimer(reference) }
            erreur = error.localizedDescription
        }
    }
    #if DEBUG
    private func photoDemo() -> Data? {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 240, height: 160))
        return renderer.image { context in
            UIColor.systemGray5.setFill(); context.fill(CGRect(x: 0, y: 0, width: 240, height: 160))
            UIColor.systemOrange.setFill(); context.fill(CGRect(x: 40, y: 40, width: 160, height: 80))
        }.jpegData(compressionQuality: 0.85)
    }
    #endif
}
