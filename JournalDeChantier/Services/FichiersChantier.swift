import Foundation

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
