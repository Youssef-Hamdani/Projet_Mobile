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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(projet.nom).font(.title2.bold())
                    Text("Projet \(projet.numero) · \(projet.client)").foregroundStyle(.secondary)
                    if !projet.adresse.isEmpty {
                        Label(projet.adresse, systemImage: "mappin.and.ellipse").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Text("Vue d’ensemble").font(.headline)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 12)], spacing: 12) {
                    indicateur("Déficiences ouvertes", valeur: "\(ouvertes)", symbole: "exclamationmark.circle", couleur: .orange)
                    indicateur("En retard", valeur: "\(enRetard)", symbole: "clock.badge.exclamationmark", couleur: .red)
                    indicateur("Jours d’intempéries", valeur: "\(intemperies)", symbole: "cloud.rain", couleur: .blue)
                    indicateur("Journal du jour", valeur: etatJournal, symbole: "book.closed", couleur: .green)
                }
                Text("Accès rapide").font(.headline)
                VStack(spacing: 0) {
                    action("Journal de chantier", symbole: "book.closed", identifiant: "quickJournalButton", action: ouvrirJournal)
                    Divider().padding(.leading, 52)
                    action("Déficiences", symbole: "checklist", identifiant: "quickDeficienciesButton", action: ouvrirDeficiences)
                    Divider().padding(.leading, 52)
                    action("Rapports", symbole: "doc.text", identifiant: "quickReportsButton", action: ouvrirRapport)
                }.background(.background, in: RoundedRectangle(cornerRadius: 16))
            }.padding()
        }
        .background(colorScheme == .dark ? Color(uiColor: .systemGroupedBackground) : Color(red: 247 / 255, green: 248 / 255, blue: 250 / 255))
    }

    private func indicateur(_ titre: String, valeur: String, symbole: String, couleur: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbole).foregroundStyle(couleur).font(.title3)
            Text(valeur).font(.title2.bold())
            Text(titre).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private func action(_ titre: String, symbole: String, identifiant: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbole).foregroundStyle(.tint).frame(width: 24)
                Text(titre).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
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
            .animation(configuration.isPressed || mouvementReduit ? nil : .smooth(duration: 0.23), value: configuration.isPressed)
    }
}
