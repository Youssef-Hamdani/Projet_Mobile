import SwiftUI
import PhotosUI
import UIKit

struct FormulaireDeficience: View {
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

    init(
        projet: Projet,
        repository: any DeficienceRepository,
        compagnies: [Entreprise],
        fichiers: FichiersChantier,
        maintenant: Date,
        modeDemo: Bool,
        apresSauvegarde: @escaping () -> Void
    ) {
        self.projet = projet
        self.repository = repository
        self.compagnies = compagnies
        self.fichiers = fichiers
        self.maintenant = maintenant
        self.modeDemo = modeDemo
        self.apresSauvegarde = apresSauvegarde
        _echeance = State(initialValue: maintenant)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Déficience") {
                    TextField("Titre", text: $titre)
                        .accessibilityIdentifier("deficiencyTitleField")
                    TextField("Description", text: $details, axis: .vertical)
                        .lineLimit(3...8)
                        .accessibilityIdentifier("deficiencyDescriptionField")
                    Picker("Gravité", selection: $gravite) {
                        ForEach(GraviteDeficience.allCases, id: \.self) {
                            Text(libelle($0))
                                .tag($0)
                        }
                    }
                    Picker("Entreprise responsable", selection: $entrepriseID) {
                        Text("Choisir une entreprise")
                            .tag(UUID?.none)
                        ForEach(compagnies, id: \.id) {
                            Text($0.nom)
                                .tag(Optional($0.id))
                        }
                    }
                    .accessibilityIdentifier("deficiencyCompanyPicker")
                    if compagnies.isEmpty {
                        Text("Ajoutez d’abord une entreprise au répertoire.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    DatePicker("Échéance", selection: $echeance, displayedComponents: .date)
                        .environment(\.timeZone, TimeZone(identifier: projet.timeZoneIdentifier) ?? .current)
                }
                Section("Photo obligatoire") {
                    PhotosPicker(selection: $photoSelectionnee, matching: .images) {
                        Label(photo == nil ? "Choisir une photo" : "Remplacer la photo", systemImage: "photo")
                    }
                    if chargementPhoto {
                        ProgressView("Chargement de la photo")
                    }
                    if let photo, let image = UIImage(data: photo) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                            .accessibilityLabel("Photo sélectionnée")
                    }
                    #if DEBUG
                    if modeDemo {
                        Button("Utiliser une photo de démonstration") {
                            photoSelectionnee = nil
                            photo = photoDemo()
                        }
                        .accessibilityIdentifier("demoPhotoButton")
                    }
                    #endif
                }
                Section("Position obligatoire") {
                    Button(position == nil ? "Choisir sur la carte" : "Modifier la position") {
                        carte = true
                    }
                    if let position {
                        LibellePositionChantier(position: position)
                            .font(.subheadline)
                    }
                    #if DEBUG
                    if modeDemo {
                        Button("Utiliser une position de démonstration") {
                            position =
                                projet.position ?? PositionChantier(latitude: 45.5019, longitude: -73.5674)
                        }
                        .accessibilityIdentifier("demoLocationButton")
                    }
                    #endif
                }
            }
            .navigationTitle("Nouvelle déficience")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: sauvegarder)
                        .disabled(chargementPhoto)
                        .accessibilityIdentifier("saveDeficiencyButton")
                }
            }
            .sheet(isPresented: $carte) {
                PositionPicker(position: $position)
            }
            .task(id: photoSelectionnee) {
                guard let selection = photoSelectionnee else {
                    chargementPhoto = false
                    return
                }
                chargementPhoto = true
                do {
                    let donnees = try await selection.loadTransferable(type: Data.self)
                    guard !Task.isCancelled else {
                        return
                    }
                    guard let donnees, let image = UIImage(data: donnees),
                        let jpeg = image.jpegData(compressionQuality: 0.85)
                    else {
                        throw ChantierErreur.champInvalide("photo")
                    }
                    photo = jpeg
                } catch {
                    if !Task.isCancelled {
                        erreur = error.localizedDescription
                    }
                }
                if !Task.isCancelled {
                    chargementPhoto = false
                }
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
    private func sauvegarder() {
        guard let entrepriseID else {
            erreur = "Choisissez une entreprise responsable."
            return
        }
        guard let photo else {
            erreur = "Choisissez une photo."
            return
        }
        guard let position else {
            erreur = "Choisissez une position."
            return
        }
        var reference: String?
        do {
            let fichier = try fichiers.conserver(photo, extensionFichier: "jpg")
            reference = fichier
            let brouillon = DeficienceBrouillon(
                titre: titre,
                details: details,
                gravite: gravite,
                entrepriseID: entrepriseID,
                echeance: echeance,
                photoReferences: [fichier],
                position: position
            )
            try repository.creerDeficience(projetID: projet.id, brouillon: brouillon)
            apresSauvegarde()
            dismiss()
        } catch {
            // Si le dépôt refuse la fiche, la photo déjà écrite n’a plus de propriétaire.
            if let reference {
                fichiers.supprimer(reference)
            }
            erreur = error.localizedDescription
        }
    }
    #if DEBUG
    private func photoDemo() -> Data? {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 240, height: 160))
        return
            renderer.image { context in
                UIColor.systemGray5.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 240, height: 160))
                UIColor.systemOrange.setFill()
                context.fill(CGRect(x: 40, y: 40, width: 160, height: 80))
            }
            .jpegData(compressionQuality: 0.85)
    }
    #endif
}
