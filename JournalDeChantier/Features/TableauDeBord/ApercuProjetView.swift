import SwiftUI

struct ApercuProjetView: View {
    let projet: Projet
    let ouvertes: Int
    let enRetard: Int
    let intemperies: Int
    let etatJournal: String
    let ouvrirJournal: () -> Void
    let ouvrirDeficiences: () -> Void
    let ouvrirRapport: () -> Void
    @Environment(\.dynamicTypeSize) private var tailleTexte

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(projet.nom)
                        .font(.largeTitle.bold())
                    Text("\(projet.numero) · \(projet.client)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !projet.adresse.isEmpty {
                        Label(projet.adresse, systemImage: "mappin.and.ellipse")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Button(action: ouvrirJournal) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Journal du jour")
                            .font(.title3.bold())
                            .foregroundStyle(.primary)
                        Text(etatJournal)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Label("Ouvrir le journal", systemImage: "arrow.right")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.tint)
                            .padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .contentShape(Rectangle())
                }
                .buttonStyle(RaccourciChantierStyle())
                .background(.background, in: RoundedRectangle(cornerRadius: 18))
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .accessibilityIdentifier("quickJournalButton")

                VStack(alignment: .leading, spacing: 10) {
                    Text("Suivi du chantier")
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(
                        columns: Array(
                            repeating: GridItem(.flexible(), spacing: 12),
                            count: tailleTexte.isAccessibilitySize ? 1 : 2
                        ),
                        spacing: 12
                    ) {
                        indicateur("Déficiences ouvertes", valeur: ouvertes, couleur: .primary)
                        indicateur("En retard", valeur: enRetard, couleur: enRetard > 0 ? .red : .primary)
                    }
                    Label(
                        intemperies == 1 ? "1 jour d’intempéries" : "\(intemperies) jours d’intempéries",
                        systemImage: "cloud.rain"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                Text("Accès rapide")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    action(
                        "Déficiences",
                        symbole: "checklist",
                        identifiant: "quickDeficienciesButton",
                        action: ouvrirDeficiences
                    )
                    Divider()
                        .padding(.leading, 52)
                    action(
                        "Rapports",
                        symbole: "doc.text",
                        identifiant: "quickReportsButton",
                        action: ouvrirRapport
                    )
                }
                .background(.background, in: RoundedRectangle(cornerRadius: 16))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private func indicateur(_ titre: String, valeur: Int, couleur: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(valeur, format: .number)
                .font(.title.bold())
                .monospacedDigit()
                .foregroundStyle(couleur)
            Text(titre)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(minHeight: tailleTexte.isAccessibilitySize ? nil : 42, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private func action(_ titre: String, symbole: String, identifiant: String, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbole)
                    .foregroundStyle(.tint)
                    .frame(width: 24)
                Text(titre)
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(RaccourciChantierStyle())
        .accessibilityIdentifier(identifiant)
    }
}

private struct RaccourciChantierStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.accentColor.opacity(0.12) : .clear)
            .scaleEffect(configuration.isPressed && !mouvementReduit ? 0.99 : 1)
            .animation(
                configuration.isPressed || mouvementReduit ? nil : .smooth(duration: 0.23),
                value: configuration.isPressed
            )
    }
}
