import SwiftUI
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
        liste.filter { deficience in
            let entreprise = compagnies.first { $0.id == deficience.entrepriseID }
            let nomEntreprise = entreprise?.nom ?? ""
            let texte = [deficience.numeroAffiche, deficience.titre, deficience.details, nomEntreprise]
                .joined(separator: " ")

            let correspondALaRecherche = recherche.isEmpty || texte.localizedStandardContains(recherche)
            guard correspondALaRecherche,
                  statut == nil || deficience.statut == statut,
                  gravite == nil || deficience.gravite == gravite,
                  entrepriseID == nil || deficience.entrepriseID == entrepriseID else {
                return false
            }
            if retardSeulement {
                return deficience.estEnRetard(a: maintenant, fuseau: projet.timeZoneIdentifier)
            }
            return true
        }
    }

    var body: some View {
        List {
            Section {
                Button("Ajouter une déficience", systemImage: "plus.circle") {
                    creation = true
                }
                .accessibilityIdentifier("addDeficiencyButton")
                TextField("Rechercher une déficience", text: $recherche)
                    .accessibilityIdentifier("searchDeficienciesField")
                DisclosureGroup(isExpanded: $filtresOuverts) {
                    Picker("Statut", selection: $statut) {
                        Text("Tous")
                            .tag(StatutDeficience?.none)
                        ForEach(StatutDeficience.allCases, id: \.self) {
                            Text(libelle($0))
                                .tag(Optional($0))
                        }
                    }
                    Picker("Gravité", selection: $gravite) {
                        Text("Toutes")
                            .tag(GraviteDeficience?.none)
                        ForEach(GraviteDeficience.allCases, id: \.self) {
                            Text(libelle($0))
                                .tag(Optional($0))
                        }
                    }
                    Picker("Entreprise", selection: $entrepriseID) {
                        Text("Toutes")
                            .tag(UUID?.none)
                        ForEach(compagnies, id: \.id) {
                            Text($0.nom)
                                .tag(Optional($0.id))
                        }
                    }
                    Toggle("En retard seulement", isOn: $retardSeulement)
                } label: {
                    Label("Filtres", systemImage: "line.3.horizontal.decrease")
                }
            }
            Section("Déficiences (\(resultats.count))") {
                if resultats.isEmpty {
                    Text(
                        liste.isEmpty
                            ? "Aucune déficience pour ce projet." : "Aucun résultat pour ces filtres."
                    )
                    .foregroundStyle(.secondary)
                }
                ForEach(resultats, id: \.id) { item in
                    NavigationLink {
                        DetailDeficience(
                            projet: projet,
                            id: item.id,
                            repository: deficiences,
                            compagnies: compagnies,
                            fichiers: fichiers,
                            maintenant: maintenant,
                            actualiserListe: charger
                        )
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(item.numeroAffiche) · \(item.titre)")
                                .font(.headline)
                            Text(
                                "\(libelle(item.statut)) · \(libelle(item.gravite)) · \(nomEntreprise(item.entrepriseID))"
                            )
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            if item.estEnRetard(a: maintenant, fuseau: projet.timeZoneIdentifier) {
                                Label("En retard", systemImage: "clock.badge.exclamationmark")
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $creation) {
            FormulaireDeficience(
                projet: projet,
                repository: deficiences,
                compagnies: compagnies,
                fichiers: fichiers,
                maintenant: maintenant,
                modeDemo: modeDemo,
                apresSauvegarde: charger
            )
        }
        .onAppear(perform: charger)
        .alert(
            "Chargement impossible",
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

    private func nomEntreprise(_ id: UUID) -> String {
        compagnies.first(where: { $0.id == id })?.nom ?? "Entreprise introuvable"
    }
    private func charger() {
        do {
            liste = try deficiences.listerDeficiences(projetID: projet.id)
            compagnies = try entreprises.listerEntreprises()
        } catch {
            erreur = error.localizedDescription
        }
    }
}

private func libelle(_ statut: StatutDeficience) -> String {
    switch statut {
    case .ouverte:
        "Ouverte"
    case .corrigee:
        "Corrigée"
    case .verifiee:
        "Vérifiée"
    }
}
func libelle(_ gravite: GraviteDeficience) -> String {
    switch gravite {
    case .mineure:
        "Mineure"
    case .majeure:
        "Majeure"
    case .critique:
        "Critique"
    }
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
                        if item.estEnRetard(a: maintenant, fuseau: projet.timeZoneIdentifier) {
                            Text("En retard")
                                .foregroundStyle(.red)
                        }
                        if let prochain = item.statut.suivant {
                            Button(prochain == .corrigee ? "Marquer corrigée" : "Marquer vérifiée") {
                                avancer(vers: prochain)
                            }
                            .accessibilityIdentifier("advanceDeficiencyStatusButton")
                        }
                    }
                    Section("Détails") {
                        Text(item.details)
                        LabeledContent(
                            "Entreprise",
                            value: compagnies.first(where: { $0.id == item.entrepriseID })?.nom
                                ?? "Entreprise introuvable"
                        )
                        LabeledContent("Échéance") {
                            Text(item.echeance, format: .dateTime.day().month().year())
                                .environment(\.timeZone, fuseau)
                        }
                        LibellePositionChantier(
                            position: PositionChantier(latitude: item.latitude, longitude: item.longitude)
                        )
                    }
                    Section("Photos") {
                        ForEach(item.photoReferences, id: \.self) { reference in
                            if let image = UIImage(contentsOfFile: fichiers.url(reference).path) {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFit()
                                    .accessibilityLabel("Photo de la déficience")
                                    .accessibilityIdentifier("deficiencyPhoto")
                            } else {
                                Text("Photo indisponible")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        Button("Supprimer la déficience", role: .destructive) {
                            confirmeSuppression = true
                        }
                        .accessibilityIdentifier("deleteDeficiencyButton")
                    }
                }
                .navigationTitle("\(item.numeroAffiche) · \(item.titre)")
                .navigationBarTitleDisplayMode(.inline)
            } else {
                ContentUnavailableView("Déficience introuvable", systemImage: "exclamationmark.circle")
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
        .confirmationDialog(
            "Supprimer la déficience ?",
            isPresented: $confirmeSuppression,
            titleVisibility: .visible
        ) {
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
    private var fuseau: TimeZone {
        TimeZone(identifier: projet.timeZoneIdentifier) ?? .current
    }
    private func charger() {
        do {
            let deficiences = try repository.listerDeficiences(projetID: projet.id)
            item = deficiences.first { deficience in deficience.id == id }
        } catch {
            erreur = error.localizedDescription
        }
    }
    private func avancer(vers prochain: StatutDeficience) {
        do {
            try repository.transitionDeficience(id: id, vers: prochain)
            charger()
            actualiserListe()
        } catch {
            erreur = error.localizedDescription
            charger()
        }
    }
}
