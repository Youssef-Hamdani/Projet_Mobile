import SwiftUI

struct EntreprisesView: View {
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
                    ContentUnavailableView(
                        "Aucune entreprise",
                        systemImage: "person.2",
                        description: Text("Ajoutez une entreprise au répertoire.")
                    )
                } else {
                    List(liste, id: \.id) { entreprise in
                        Button {
                            entrepriseModifiee = entreprise
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entreprise.nom)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(entreprise.corpsMetier)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                if !entreprise.contact.isEmpty {
                                    Text(entreprise.contact)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Entreprises")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Ajouter une entreprise", systemImage: "plus") {
                        creation = true
                    }
                    .accessibilityIdentifier("addCompanyButton")
                }
            }
            .sheet(isPresented: $creation) {
                FormulaireEntreprise(repository: repository, entreprise: nil, apresSauvegarde: charger)
            }
            .sheet(item: $entrepriseModifiee) { entreprise in
                FormulaireEntreprise(repository: repository, entreprise: entreprise, apresSauvegarde: charger)
            }
            .onAppear(perform: charger)
            .alert(
                "Une erreur est survenue",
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
    private func charger() {
        do {
            liste = try repository.listerEntreprises()
        } catch {
            erreur = error.localizedDescription
        }
    }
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
    init(repository: any EntrepriseRepository, entreprise: Entreprise?, apresSauvegarde: @escaping () -> Void)
    {
        self.repository = repository
        self.entreprise = entreprise
        self.apresSauvegarde = apresSauvegarde
        _nom = State(initialValue: entreprise?.nom ?? "")
        _corpsMetier = State(initialValue: entreprise?.corpsMetier ?? "")
        _contact = State(initialValue: entreprise?.contact ?? "")
    }
    var body: some View {
        NavigationStack {
            Form {
                TextField("Nom", text: $nom)
                    .accessibilityIdentifier("companyNameField")
                TextField("Corps de métier", text: $corpsMetier)
                    .accessibilityIdentifier("companyTradeField")
                TextField("Contact", text: $contact)
                    .accessibilityIdentifier("companyContactField")
            }
            .navigationTitle(entreprise == nil ? "Nouvelle entreprise" : "Modifier l’entreprise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: sauvegarder)
                        .accessibilityIdentifier("saveCompanyButton")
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
        do {
            let brouillon = EntrepriseBrouillon(nom: nom, corpsMetier: corpsMetier, contact: contact)
            try repository.enregistrerEntreprise(id: entreprise?.id, brouillon: brouillon)
            apresSauvegarde()
            dismiss()
        } catch {
            erreur = error.localizedDescription
        }
    }
}
