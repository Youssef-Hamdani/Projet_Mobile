import UIKit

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
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(
            "Journal-de-chantier-\(UUID()).pdf"
        )

        func style(
            _ taille: CGFloat,
            _ graisse: UIFont.Weight,
            _ couleur: UIColor
        ) -> [NSAttributedString.Key: Any] {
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
        format.documentInfo = [
            kCGPDFContextTitle as String: titre, kCGPDFContextCreator as String: "Journal de chantier"
        ]
        let moteurPDF = UIGraphicsPDFRenderer(bounds: page, format: format)
        try moteurPDF.writePDF(to: url) { contexte in
            // Cette position avance avec chaque bloc et repart en haut à chaque nouvelle page.
            var positionVerticale: CGFloat = 0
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
                ("JOURNAL DE CHANTIER" as NSString)
                    .draw(
                        at: CGPoint(x: marge, y: premiere ? 27 : 13),
                        withAttributes: marque
                    )
                (titre as NSString)
                    .draw(
                        at: CGPoint(x: marge, y: premiere ? 49 : 29),
                        withAttributes: premiere ? titreInitial : titreSuite
                    )
                remplir(CGRect(x: marge, y: bas + 15, width: largeur, height: 1), panneau)
                let pagination = "Page \(numeroPage)" as NSString
                pagination.draw(
                    at: CGPoint(
                        x: page.width - marge - pagination.size(withAttributes: folio).width,
                        y: bas + 23
                    ),
                    withAttributes: folio
                )
                positionVerticale = hauteur + (premiere ? 22 : 18)
            }

            func tracerTexte(
                _ contenu: String,
                attributs: [NSAttributedString.Key: Any],
                retrait: CGFloat = 0,
                distanceApres: CGFloat = 6,
                fond: UIColor? = nil
            ) {
                guard !contenu.isEmpty else {
                    return
                }
                let chaine = NSAttributedString(string: contenu, attributes: attributs)
                let stockageTexte = NSTextStorage(attributedString: chaine)
                let gestionnaireDisposition = NSLayoutManager()
                let conteneur = NSTextContainer(
                    size: CGSize(width: largeur - 2 * retrait, height: .greatestFiniteMagnitude)
                )
                conteneur.lineFragmentPadding = 0
                stockageTexte.addLayoutManager(gestionnaireDisposition)
                gestionnaireDisposition.addTextContainer(conteneur)
                let glyphes = gestionnaireDisposition.glyphRange(for: conteneur)
                let hauteur = ceil(gestionnaireDisposition.usedRect(for: conteneur).height)
                if let fond {
                    if positionVerticale + hauteur + 36 > bas && hauteur + 36 <= bas - 90 {
                        nouvellePage()
                    }
                    remplir(
                        CGRect(x: marge, y: positionVerticale, width: largeur, height: min(hauteur + 12, bas - positionVerticale)),
                        fond
                    )
                    positionVerticale += 6
                }
                // Couper aux lignes mesurées par TextKit pour garder le texte lisible d’une page à l’autre.
                gestionnaireDisposition.enumerateLineFragments(forGlyphRange: glyphes) { fragment, _, _, plage, _ in
                    let hauteurLigne = ceil(fragment.height)
                    if positionVerticale + hauteurLigne > bas {
                        nouvellePage()
                    }
                    gestionnaireDisposition.drawGlyphs(
                        forGlyphRange: plage,
                        at: CGPoint(x: marge + retrait, y: positionVerticale - fragment.minY)
                    )
                    positionVerticale += hauteurLigne
                }
                positionVerticale += distanceApres
            }

            nouvellePage()
            tracerTexte(sousTitre, attributs: style(11, .medium, secondaire), distanceApres: 14)
            for bloc in blocs {
                switch bloc {
                case .rubrique(let titre):
                    if positionVerticale + 42 > bas {
                        nouvellePage()
                    }
                    positionVerticale += 4
                    tracerTexte(titre, attributs: rubrique, retrait: 10, distanceApres: 12, fond: panneau)
                case .texte(let contenu):
                    tracerTexte(contenu, attributs: corps)
                case .image(let image, let legende, let hauteurMaximale):
                    guard image.size.width > 0, image.size.height > 0 else {
                        continue
                    }
                    let echelle = min(
                        1,
                        (largeur - 20) / image.size.width,
                        hauteurMaximale / image.size.height
                    )
                    let taille = CGSize(
                        width: image.size.width * echelle,
                        height: image.size.height * echelle
                    )
                    let legendeFormatee = NSAttributedString(string: legende, attributes: legendeImage)
                    let cadreLegende = legendeFormatee.boundingRect(
                        with: CGSize(width: largeur - 20, height: .greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        context: nil
                    )
                    let hauteurLegende = ceil(cadreLegende.height)
                    let hauteur = taille.height + hauteurLegende + 32
                    if positionVerticale + hauteur > bas {
                        nouvellePage()
                    }
                    remplir(CGRect(x: marge, y: positionVerticale, width: largeur, height: hauteur), panneau)
                    positionVerticale += 8
                    tracerTexte(legende, attributs: legendeImage, retrait: 10, distanceApres: 8)
                    image.draw(
                        in: CGRect(x: marge + 10, y: positionVerticale, width: taille.width, height: taille.height)
                    )
                    positionVerticale += taille.height + 24
                }
            }
        }
        return url
    }
}
