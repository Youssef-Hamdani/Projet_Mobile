#if DEBUG
import UIKit

struct MeteoDemoService: MeteoService {
    func obtenir(position: PositionChantier, jour: String, fuseau: String) async throws -> MeteoSaisie {
        MeteoSaisie(
            temperature: 8,
            precipitations: 2,
            conditions: "Couvert",
            source: .api,
            modifieeManuellement: false
        )
    }
}

@MainActor
enum DonneesDemo {
    static func preparer(repository: SwiftDataChantierRepository, fichiers: FichiersChantier, date: Date)
        throws -> UUID
    {
        let entreprise = try repository.enregistrerEntreprise(
            id: nil,
            brouillon: EntrepriseBrouillon(
                nom: "Entreprise ABC",
                corpsMetier: "Vitrerie",
                contact: "Contact fictif"
            )
        )
        let position = PositionChantier(latitude: 45.5019, longitude: -73.5674)
        let projet = try repository.enregistrerProjet(
            id: nil,
            brouillon: ProjetBrouillon(
                numero: "CH-2026-001",
                nom: "École secondaire",
                client: "Construction Boréal",
                adresse: "100, avenue du Chantier",
                position: position
            )
        )
        let jour = JourChantier.cle(pour: date, fuseau: projet.timeZoneIdentifier)
        try repository.enregistrerJournal(
            id: nil,
            projetID: projet.id,
            jour: jour,
            brouillon: JournalBrouillon(
                travaux: "Pose des cloisons et contrôle des ouvertures.",
                meteo: MeteoSaisie(
                    temperature: 8,
                    precipitations: 2,
                    conditions: "Couvert",
                    source: .manuelle,
                    modifieeManuellement: true
                ),
                presences: [PresenceBrouillon(entrepriseID: entreprise.id, effectif: 8)]
            )
        )
        for (titre, jours, gravite) in [
            ("Vitre endommagée", -1, GraviteDeficience.majeure),
            ("Joint d’étanchéité incomplet", 2, .mineure),
            ("Fixation de garde-corps", -2, .critique),
            ("Signalisation à déplacer", 3, .mineure)
        ] {
            let reference = try fichiers.conserver(photo(), extensionFichier: "jpg")
            do {
                try repository.creerDeficience(
                    projetID: projet.id,
                    brouillon: DeficienceBrouillon(
                        titre: titre,
                        details: "Constat synthétique pour la prévisualisation.",
                        gravite: gravite,
                        entrepriseID: entreprise.id,
                        echeance: date.addingTimeInterval(Double(jours) * 86_400),
                        photoReferences: [reference],
                        position: position
                    )
                )
            } catch {
                fichiers.supprimer(reference)
                throw error
            }
        }
        return projet.id
    }

    static func exporter(
        projets: any ProjetRepository,
        entreprises: any EntrepriseRepository,
        journaux: any JournalRepository,
        deficiences: any DeficienceRepository,
        url: URL
    ) throws {
        let entreprisesJSON: [[String: Any]] = try entreprises.listerEntreprises()
            .map {
                ["id": $0.id.uuidString, "nom": $0.nom, "corpsMetier": $0.corpsMetier, "contact": $0.contact]
            }
        let projetsJSON: [[String: Any]] = try projets.listerProjets()
            .map { projet in
                let journauxJSON: [[String: Any]] = try journaux.listerJournaux(projetID: projet.id)
                    .map { journal in
                        let presences = try journaux.listerPresences(journalID: journal.id)
                            .map {
                                ["entrepriseID": $0.entrepriseID.uuidString, "effectif": $0.effectif]
                                    as [String: Any]
                            }
                        var entree: [String: Any] = [
                            "id": journal.id.uuidString, "jour": journal.jour, "travaux": journal.travaux,
                            "signe": journal.signatureReference != nil, "presences": presences
                        ]
                        if let meteo = journal.meteo {
                            entree["meteo"] = [
                                "temperature": valeur(meteo.temperature),
                                "precipitations": valeur(meteo.precipitations),
                                "conditions": valeur(meteo.conditions), "source": meteo.source.rawValue,
                                "modifieeManuellement": meteo.modifieeManuellement
                            ]
                        }
                        return entree
                    }
                let deficiencesJSON: [[String: Any]] = try deficiences.listerDeficiences(projetID: projet.id)
                    .map {
                        [
                            "id": $0.id.uuidString, "numero": $0.numeroAffiche, "titre": $0.titre,
                            "details": $0.details,
                            "gravite": $0.gravite.rawValue, "statut": $0.statut.rawValue,
                            "entrepriseID": $0.entrepriseID.uuidString,
                            "echeance": JourChantier.cle(
                                pour: $0.echeance,
                                fuseau: projet.timeZoneIdentifier
                            ),
                            "latitude": $0.latitude, "longitude": $0.longitude,
                            "nombrePhotos": $0.photoReferences.count
                        ]
                    }
                return [
                    "id": projet.id.uuidString, "numero": projet.numero, "nom": projet.nom,
                    "client": projet.client,
                    "adresse": projet.adresse, "latitude": valeur(projet.latitude),
                    "longitude": valeur(projet.longitude),
                    "fuseau": projet.timeZoneIdentifier, "journaux": journauxJSON,
                    "deficiences": deficiencesJSON
                ]
            }
        let contenu = try JSONSerialization.data(
            withJSONObject: [
                "mode": "demo", "projets": projetsJSON, "entreprises": entreprisesJSON
            ],
            options: [.prettyPrinted, .sortedKeys]
        )
        try contenu.write(to: url, options: .atomic)
    }

    private static func valeur<T>(_ valeur: T?) -> Any {
        if let valeur {
            return valeur
        }
        return NSNull()
    }

    private static func photo() throws -> Data {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 180))
            .image { contexte in
                UIColor.systemGray5.setFill()
                contexte.fill(CGRect(x: 0, y: 0, width: 300, height: 180))
                UIColor.systemBlue.withAlphaComponent(0.3).setFill()
                contexte.fill(CGRect(x: 40, y: 30, width: 220, height: 120))
                UIColor.darkGray.setStroke()
                contexte.cgContext.stroke(CGRect(x: 40, y: 30, width: 220, height: 120), width: 7)
                contexte.cgContext.move(to: CGPoint(x: 120, y: 50))
                contexte.cgContext.addLine(to: CGPoint(x: 150, y: 95))
                contexte.cgContext.addLine(to: CGPoint(x: 135, y: 103))
                contexte.cgContext.addLine(to: CGPoint(x: 175, y: 137))
                contexte.cgContext.strokePath()
            }
        guard let jpeg = image.jpegData(compressionQuality: 0.8) else {
            throw ErreurService.fichierVide
        }
        return jpeg
    }
}
#endif
