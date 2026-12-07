import Foundation

struct FichiersChantier {
    let dossier: URL

    func conserver(_ donnees: Data, extensionFichier: String) throws -> String {
        guard !donnees.isEmpty else {
            throw ErreurService.fichierVide
        }
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        let reference = "\(UUID().uuidString).\(extensionFichier)"
        // Écrire en une seule opération visible évite de laisser une pièce partiellement enregistrée.
        try donnees.write(to: url(reference), options: .atomic)
        return reference
    }

    func url(_ reference: String) -> URL {
        dossier.appendingPathComponent(reference)
    }

    func existe(_ reference: String) -> Bool {
        // Le magasin conserve un nom de fichier relatif au dossier des pièces.
        guard !reference.isEmpty, reference != ".", reference != "..",
            reference == (reference as NSString).lastPathComponent
        else {
            return false
        }
        var estDossier: ObjCBool = false
        return FileManager.default.fileExists(atPath: url(reference).path, isDirectory: &estDossier)
            && !estDossier.boolValue
    }

    func supprimer(_ reference: String) {
        guard existe(reference) else {
            return
        }
        // Le nettoyage intervient après une autre opération. Il ne fait pas remonter ses propres erreurs.
        try? FileManager.default.removeItem(at: url(reference))
    }
}

enum ErreurService: LocalizedError {
    case meteoIndisponible, fichierVide

    var errorDescription: String? {
        switch self {
        case .meteoIndisponible:
            "Météo automatique indisponible. Vous pouvez saisir les valeurs manuellement."
        case .fichierVide:
            "Le fichier sélectionné est vide."
        }
    }
}
