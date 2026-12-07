import SwiftUI

enum SectionProjet: Hashable {
    case apercu, journal, deficiences
}

struct ProjetsView: View {
    let projets: any ProjetRepository
    let entreprises: any EntrepriseRepository
    var section: SectionProjet = .apercu
    var projetID: UUID? = nil
    let detail: (Projet, SectionProjet, Binding<Bool>) -> AnyView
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
                    ContentUnavailableView(
                        "Aucun projet",
                        systemImage: "building.2",
                        description: Text("Ajoutez un projet pour commencer.")
                    )
                } else {
                    List(liste, id: \.id) { projet in
                        NavigationLink(value: projet.id) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(projet.nom)
                                    .font(.headline)
                                Text("\(projet.numero) · \(projet.client)")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                if !projet.adresse.isEmpty {
                                    Label(projet.adresse, systemImage: "mappin.and.ellipse")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 5)
                        }
                    }
                }
            }
            .navigationTitle("Projets")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Entreprises", systemImage: "person.2") {
                        gestionEntreprises = true
                    }
                    .accessibilityIdentifier("companiesButton")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Ajouter un projet", systemImage: "plus") {
                        creation = true
                    }
                    .accessibilityIdentifier("addProjectButton")
                }
            }
            .navigationDestination(for: UUID.self) { id in
                ProjetDestination(
                    id: id,
                    section: section,
                    repository: projets,
                    detail: detail,
                    rafraichir: charger
                )
            }
            .navigationDestination(item: $selection) { id in
                ProjetDestination(
                    id: id,
                    section: section,
                    repository: projets,
                    detail: detail,
                    rafraichir: charger
                )
            }
            .sheet(isPresented: $creation) {
                FormulaireProjet(repository: projets, projet: nil) { _ in
                    charger()
                }
            }
            .sheet(isPresented: $gestionEntreprises) {
                EntreprisesView(repository: entreprises)
            }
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
        do {
            liste = try projets.listerProjets()
        } catch {
            erreur = error.localizedDescription
        }
    }
}

private struct ProjetDestination: View {
    let id: UUID
    let section: SectionProjet
    let repository: any ProjetRepository
    let detail: (Projet, SectionProjet, Binding<Bool>) -> AnyView
    let rafraichir: () -> Void
    @State private var projet: Projet?
    @State private var modification = false
    @State private var erreur: String?

    var body: some View {
        Group {
            if let projet {
                detail(projet, section, $modification)
                    .navigationTitle(projet.nom)
                    .navigationBarTitleDisplayMode(.inline)
                    .sheet(isPresented: $modification) {
                        FormulaireProjet(repository: repository, projet: projet) { _ in
                            charger()
                            rafraichir()
                        }
                    }
            } else {
                ContentUnavailableView("Projet introuvable", systemImage: "building.2")
            }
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
    private func charger() {
        do {
            projet = try repository.projet(id: id)
        } catch {
            erreur = error.localizedDescription
        }
    }
}
