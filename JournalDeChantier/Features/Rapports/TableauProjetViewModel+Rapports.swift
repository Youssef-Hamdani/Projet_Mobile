import Foundation
import ImageIO
import PencilKit
import UIKit

extension TableauProjetViewModel {
    func preparerRapport(projet: Projet, journaux: any JournalRepository, entreprises: any EntrepriseRepository,
                        fichiers: FichiersChantier, quotidien: Bool) {
        urlRapport = nil
        erreur = nil
        do {
            let societes = Dictionary(uniqueKeysWithValues: try entreprises.listerEntreprises().map { ($0.id, $0) })
            let service = RapportPDFService()
            let sousTitre = "\(projet.numero) · \(projet.nom)\nClient : \(projet.client)\nAdresse : \(projet.adresse)"
            if quotidien {
                guard let journal = listeJournaux.first(where: { $0.id == journalID }) else {
                    erreur = "Choisissez un journal enregistré."
                    return
                }
                let presences = try journaux.listerPresences(journalID: journal.id)
                var blocs: [RapportPDFService.Bloc] = [
                    .rubrique("\(journal.jour) · \(journal.signatureReference == nil ? "Brouillon" : "Signé")"),
                    .rubrique("Conditions météo"),
                ]
                let meteo = journal.meteo
                let donneesMeteo = [
                    meteo?.conditions,
                    meteo?.temperature.map { "Température : \($0) °C" },
                    meteo?.precipitations.map { "Précipitations : \($0) mm" },
                ].compactMap { $0 }
                blocs += donneesMeteo.isEmpty ? [.texte("Aucune donnée météo enregistrée.")] : donneesMeteo.map(RapportPDFService.Bloc.texte)
                blocs.append(.rubrique("Effectifs · \(presences.reduce(0) { $0 + $1.effectif }) au total"))
                blocs += presences.map {
                    let entreprise = societes[$0.entrepriseID]
                    let nom = entreprise.map { "\($0.nom) (\($0.corpsMetier))" } ?? "Entreprise"
                    return .texte("\(nom) : \($0.effectif)")
                }
                if presences.isEmpty { blocs.append(.texte("Aucune présence enregistrée.")) }
                blocs += [.rubrique("Travaux réalisés"), .texte(journal.travaux.isEmpty ? "Aucun travail consigné." : journal.travaux)]
                if let reference = journal.signatureReference {
                    let legende = journal.signeLe.map {
                        "Signature du journal · \(JourChantier.cle(pour: $0, fuseau: projet.timeZoneIdentifier))"
                    } ?? "Signature du journal"
                    if fichiers.existe(reference),
                       let donnees = try? Data(contentsOf: fichiers.url(reference)),
                       let dessin = try? PKDrawing(data: donnees), !dessin.bounds.isEmpty {
                        let echelle = min(2, 950 / max(dessin.bounds.width, dessin.bounds.height))
                        let tracésNoirs = dessin.strokes.map { trace in
                            PKStroke(ink: PKInk(trace.ink.inkType, color: .black),
                                     path: trace.path, transform: trace.transform, mask: trace.mask)
                        }
                        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                            let image = PKDrawing(strokes: tracésNoirs)
                                .image(from: dessin.bounds.insetBy(dx: -3, dy: -3), scale: echelle)
                            blocs.append(.image(image, legende: legende, hauteurMaximale: 90))
                        }
                    } else {
                        blocs.append(.rubrique(legende))
                        blocs.append(.texte("Le fichier de signature est indisponible."))
                    }
                }
                urlRapport = try service.produire(titre: "Journal quotidien", sousTitre: sousTitre, blocs: blocs)
            } else {
                let blocs = listeDeficiences.flatMap { deficience -> [RapportPDFService.Bloc] in
                    let echeance = JourChantier.cle(pour: deficience.echeance, fuseau: projet.timeZoneIdentifier)
                    let photos = deficience.photoReferences
                    var blocs: [RapportPDFService.Bloc] = [
                        .rubrique("\(deficience.numeroAffiche) · \(deficience.titre)"),
                        .texte("\(deficience.gravite.rawValue.capitalized) · \(deficience.statut.libelle) · Échéance \(echeance)"),
                        .texte("Responsable : \(societes[deficience.entrepriseID]?.nom ?? "Entreprise")"),
                        .texte("Position : \(deficience.latitude), \(deficience.longitude) · Photos : \(photos.count)"),
                        .texte(deficience.details),
                    ]
                    for (index, reference) in photos.enumerated() {
                        let legende = "\(deficience.numeroAffiche) · Photo \(index + 1)"
                        if fichiers.existe(reference), let image = photo(url: fichiers.url(reference)) {
                            blocs.append(.image(image, legende: legende))
                        } else {
                            blocs.append(.texte("\(legende) indisponible"))
                        }
                    }
                    return blocs
                }
                let sommaire = "Nombre de déficiences : \(listeDeficiences.count)"
                urlRapport = try service.produire(titre: "Déficiences du projet", sousTitre: sousTitre,
                                                 blocs: [.texte(sommaire)] + blocs)
            }
        } catch {
            erreur = error.localizedDescription
        }
    }

    private func photo(url: URL) -> UIImage? {
        let options: [String: Any] = [kCGImageSourceCreateThumbnailFromImageAlways as String: true,
                                      kCGImageSourceCreateThumbnailWithTransform as String: true,
                                      kCGImageSourceThumbnailMaxPixelSize as String: 1100]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}

extension StatutDeficience {
    var libelle: String {
        switch self {
        case .ouverte: "Ouverte"
        case .corrigee: "Corrigée"
        case .verifiee: "Vérifiée"
        }
    }
}
