import Foundation
import UIKit

struct FichiersChantier {
    let dossier: URL

    func conserver(_ donnees: Data, extensionFichier: String) throws -> String {
        guard !donnees.isEmpty else { throw ErreurService.fichierVide }
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        let reference = "\(UUID().uuidString).\(extensionFichier)"
        try donnees.write(to: url(reference), options: .atomic)
        return reference
    }

    func url(_ reference: String) -> URL {
        dossier.appendingPathComponent(reference)
    }

    func existe(_ reference: String) -> Bool {
        guard !reference.isEmpty, reference != ".", reference != "..",
              reference == (reference as NSString).lastPathComponent else { return false }
        var estDossier: ObjCBool = false
        return FileManager.default.fileExists(atPath: url(reference).path, isDirectory: &estDossier) && !estDossier.boolValue
    }

    func supprimer(_ reference: String) {
        guard existe(reference) else { return }
        try? FileManager.default.removeItem(at: url(reference))
    }
}

enum ErreurService: LocalizedError {
    case meteoIndisponible, fichierVide

    var errorDescription: String? {
        switch self {
        case .meteoIndisponible: "Météo automatique indisponible. Vous pouvez saisir les valeurs manuellement."
        case .fichierVide: "Le fichier sélectionné est vide."
        }
    }
}

protocol MeteoService {
    func obtenir(position: PositionChantier, jour: String, fuseau: String) async throws -> MeteoSaisie
}

struct OpenMeteoService: MeteoService {
    func obtenir(position: PositionChantier, jour: String, fuseau: String) async throws -> MeteoSaisie {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = TimeZone(identifier: fuseau) ?? .gmt
        let limite = calendrier.date(byAdding: .day, value: -7, to: .now) ?? .distantPast
        let archive = jour < JourChantier.cle(pour: limite, fuseau: fuseau)
        var composants = URLComponents()
        composants.scheme = "https"
        composants.host = archive ? "archive-api.open-meteo.com" : "api.open-meteo.com"
        composants.path = archive ? "/v1/archive" : "/v1/forecast"
        composants.queryItems = [
            URLQueryItem(name: "latitude", value: String(position.latitude)),
            URLQueryItem(name: "longitude", value: String(position.longitude)),
            URLQueryItem(name: "daily", value: "temperature_2m_mean,precipitation_sum,weather_code"),
            URLQueryItem(name: "timezone", value: fuseau),
            URLQueryItem(name: "start_date", value: jour),
            URLQueryItem(name: "end_date", value: jour)
        ]
        guard let url = composants.url else { throw ErreurService.meteoIndisponible }
        let (donnees, reponse) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
        guard let http = reponse as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ErreurService.meteoIndisponible
        }
        let valeurs = try JSONDecoder().decode(Reponse.self, from: donnees).daily
        let temperature = valeurs.temperature.first.flatMap { $0 }
        let precipitations = valeurs.precipitations.first.flatMap { $0 }
        let code = valeurs.code.first.flatMap { $0 }
        guard temperature != nil || precipitations != nil || code != nil else { throw ErreurService.meteoIndisponible }
        return MeteoSaisie(
            temperature: temperature,
            precipitations: precipitations,
            conditions: code.map(description),
            source: .api,
            modifieeManuellement: false
        )
    }

    private func description(_ code: Int) -> String {
        switch code {
        case 0: "Ciel dégagé"
        case 1...3: "Nuageux"
        case 45, 48: "Brouillard"
        case 51...57: "Bruine"
        case 61...67, 80...82: "Pluie"
        case 71...77, 85, 86: "Neige"
        case 95...99: "Orage"
        default: "Conditions inconnues"
        }
    }

    private struct Reponse: Decodable {
        let daily: Valeurs
    }

    private struct Valeurs: Decodable {
        let temperature: [Double?]
        let precipitations: [Double?]
        let code: [Int?]

        enum CodingKeys: String, CodingKey {
            case temperature = "temperature_2m_mean"
            case precipitations = "precipitation_sum"
            case code = "weather_code"
        }
    }
}

@MainActor
struct RapportPDFService {
    enum Bloc {
        case rubrique(String)
        case texte(String)
        case image(UIImage, legende: String, hauteurMaximale: CGFloat = 230)
    }

    func produire(titre: String, sousTitre: String, blocs: [Bloc]) throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let marge: CGFloat = 42
        let largeur = page.width - 2 * marge
        let bas = page.height - 60
        let encre = UIColor(red: 0.12, green: 0.17, blue: 0.22, alpha: 1)
        let secondaire = UIColor(red: 0.27, green: 0.33, blue: 0.39, alpha: 1)
        let panneau = UIColor(red: 0.94, green: 0.96, blue: 0.97, alpha: 1)
        let accent = UIColor(red: 0.90, green: 0.50, blue: 0.19, alpha: 1)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Journal-de-chantier-\(UUID()).pdf")

        func style(_ taille: CGFloat, _ graisse: UIFont.Weight, _ couleur: UIColor) -> [NSAttributedString.Key: Any] {
            [.font: UIFont.systemFont(ofSize: taille, weight: graisse), .foregroundColor: couleur]
        }

        let corps = style(11, .regular, encre)
        let rubrique = style(12, .semibold, encre)
        let legendeImage = style(10, .medium, secondaire)
        let folio = style(9, .regular, secondaire)
        let marque = style(9, .semibold, UIColor(white: 0.89, alpha: 1))
        let titreInitial = style(31, .bold, .white)
        let titreSuite = style(19, .bold, .white)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: titre, kCGPDFContextCreator as String: "Journal de chantier"]
        try UIGraphicsPDFRenderer(bounds: page, format: format).writePDF(to: url) { contexte in
            var y: CGFloat = 0
            var numeroPage = 0

            func remplir(_ rect: CGRect, _ couleur: UIColor) {
                contexte.cgContext.setFillColor(couleur.cgColor)
                contexte.cgContext.fill(rect)
            }

            func nouvellePage() {
                contexte.beginPage()
                numeroPage += 1
                let premiere = numeroPage == 1
                let hauteur: CGFloat = premiere ? 114 : 72
                remplir(CGRect(x: 0, y: 0, width: page.width, height: hauteur), encre)
                remplir(CGRect(x: marge, y: hauteur - 3, width: 36, height: 3), accent)
                ("JOURNAL DE CHANTIER" as NSString).draw(
                    at: CGPoint(x: marge, y: premiere ? 27 : 13),
                    withAttributes: marque
                )
                (titre as NSString).draw(
                    at: CGPoint(x: marge, y: premiere ? 49 : 29),
                    withAttributes: premiere ? titreInitial : titreSuite
                )
                remplir(CGRect(x: marge, y: bas + 15, width: largeur, height: 1), panneau)
                let pagination = "Page \(numeroPage)" as NSString
                pagination.draw(at: CGPoint(x: page.width - marge - pagination.size(withAttributes: folio).width, y: bas + 23),
                                withAttributes: folio)
                y = hauteur + (premiere ? 22 : 18)
            }

            func tracerTexte(_ contenu: String, attributs: [NSAttributedString.Key: Any],
                             retrait: CGFloat = 0, distanceApres: CGFloat = 6, fond: UIColor? = nil) {
                guard !contenu.isEmpty else { return }
                let chaine = NSAttributedString(string: contenu, attributes: attributs)
                let stock = NSTextStorage(attributedString: chaine)
                let plan = NSLayoutManager()
                let conteneur = NSTextContainer(size: CGSize(width: largeur - 2 * retrait, height: .greatestFiniteMagnitude))
                conteneur.lineFragmentPadding = 0
                stock.addLayoutManager(plan)
                plan.addTextContainer(conteneur)
                let glyphes = plan.glyphRange(for: conteneur)
                let hauteur = ceil(plan.usedRect(for: conteneur).height)
                if let fond {
                    if y + hauteur + 36 > bas && hauteur + 36 <= bas - 90 { nouvellePage() }
                    remplir(CGRect(x: marge, y: y, width: largeur, height: min(hauteur + 12, bas - y)), fond)
                    y += 6
                }
                plan.enumerateLineFragments(forGlyphRange: glyphes) { fragment, _, _, plage, _ in
                    if y + ceil(fragment.height) > bas { nouvellePage() }
                    plan.drawGlyphs(forGlyphRange: plage, at: CGPoint(x: marge + retrait, y: y - fragment.minY))
                    y += ceil(fragment.height)
                }
                y += distanceApres
            }

            nouvellePage()
            tracerTexte(sousTitre, attributs: style(11, .medium, secondaire), distanceApres: 14)
            for bloc in blocs {
                switch bloc {
                case .rubrique(let titre):
                    if y + 42 > bas { nouvellePage() }
                    y += 4
                    tracerTexte(titre, attributs: rubrique, retrait: 10, distanceApres: 12, fond: panneau)
                case .texte(let contenu):
                    tracerTexte(contenu, attributs: corps)
                case .image(let image, let legende, let hauteurMaximale):
                    guard image.size.width > 0, image.size.height > 0 else { continue }
                    let echelle = min(1, (largeur - 20) / image.size.width, hauteurMaximale / image.size.height)
                    let taille = CGSize(width: image.size.width * echelle, height: image.size.height * echelle)
                    let hauteurLegende = ceil(NSAttributedString(string: legende, attributes: legendeImage).boundingRect(
                        with: CGSize(width: largeur - 20, height: .greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil
                    ).height)
                    let hauteur = taille.height + hauteurLegende + 32
                    if y + hauteur > bas { nouvellePage() }
                    remplir(CGRect(x: marge, y: y, width: largeur, height: hauteur), panneau)
                    y += 8
                    tracerTexte(legende, attributs: legendeImage, retrait: 10, distanceApres: 8)
                    image.draw(in: CGRect(x: marge + 10, y: y, width: taille.width, height: taille.height))
                    y += taille.height + 24
                }
            }
        }
        return url
    }
}
