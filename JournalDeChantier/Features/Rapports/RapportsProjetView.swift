import QuickLook
import SwiftUI

struct RapportsProjetView: View {
    private enum Rapport {
        case journal, deficiences

        var titre: String {
            switch self {
            case .journal:
                "Préparer le journal PDF"
            case .deficiences:
                "Préparer les déficiences en PDF"
            }
        }

        var confirmation: String {
            switch self {
            case .journal:
                "Journal PDF prêt"
            case .deficiences:
                "Rapport des déficiences prêt"
            }
        }
    }

    // Le sélecteur écrit l’identifiant du journal dans le ViewModel utilisé pour produire le PDF.
    @Bindable var modele: TableauProjetViewModel
    let preparer: (Bool) -> Void
    @Environment(\.dismiss) private var fermer
    @State private var preparation: Rapport?
    @State private var rapportPret: Rapport?
    @State private var apercuPDF: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Journal", selection: $modele.journalID) {
                        if modele.listeJournaux.isEmpty {
                            Text("Aucun")
                                .tag(UUID?.none)
                        }
                        ForEach(modele.listeJournaux, id: \.id) { journal in
                            Text(journal.jour)
                                .tag(Optional(journal.id))
                        }
                    }
                    .disabled(preparation != nil)
                    bouton(.journal, symbole: "doc.text")
                        .buttonStyle(.borderedProminent)
                        .disabled(modele.journalID == nil || preparation != nil)
                        .accessibilityIdentifier("prepareJournalPDFButton")
                }
                Section {
                    bouton(.deficiences, symbole: "checklist")
                        .buttonStyle(.bordered)
                        .disabled(preparation != nil)
                        .accessibilityIdentifier("prepareDeficienciesPDFButton")
                }

                if let rapportPret, let url = modele.urlRapport {
                    Section {
                        Label(rapportPret.confirmation, systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.green)
                            .accessibilityIdentifier("pdfReadyStatus")
                        Button("Afficher le PDF", systemImage: "doc.text.magnifyingglass") {
                            apercuPDF = url
                        }
                        .accessibilityIdentifier("openPDFButton")
                        ShareLink(item: url) { Label("Partager le PDF", systemImage: "square.and.arrow.up") }
                    }
                } else if preparation == nil, let erreur = modele.erreur {
                    Section {
                        Label(erreur, systemImage: "exclamationmark.circle")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Rapports PDF")
            .navigationBarTitleDisplayMode(.inline)
            .quickLookPreview($apercuPDF)
            .sensoryFeedback(.success, trigger: modele.urlRapport) { _, url in url != nil }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") {
                        fermer()
                    }
                }
            }
            .onChange(of: modele.journalID) {
                if rapportPret == .journal {
                    rapportPret = nil
                    modele.urlRapport = nil
                }
            }
            .task(id: preparation) {
                guard let rapport = preparation else {
                    return
                }
                // Laisser SwiftUI afficher la progression avant le rendu UIKit synchrone.
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else {
                    return
                }
                preparer(rapport == .journal)
                rapportPret = modele.urlRapport == nil ? nil : rapport
                preparation = nil
            }
        }
    }

    private func bouton(_ rapport: Rapport, symbole: String) -> some View {
        Button {
            rapportPret = nil
            modele.urlRapport = nil
            preparation = rapport
        } label: {
            HStack {
                if preparation == rapport {
                    ProgressView()
                        .tint(rapport == .journal ? .white : .accentColor)
                    Text("Préparation du PDF…")
                } else {
                    Label(rapport.titre, systemImage: symbole)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 36)
        }
    }
}
