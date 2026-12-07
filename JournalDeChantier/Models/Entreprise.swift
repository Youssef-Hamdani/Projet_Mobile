import Foundation
import SwiftData

struct EntrepriseBrouillon {
    var nom = ""
    var corpsMetier = ""
    var contact = ""
}

@Model final class Entreprise {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var nom: String
    private(set) var corpsMetier: String
    private(set) var contact: String

    init(id: UUID = UUID(), brouillon: EntrepriseBrouillon) {
        self.id = id
        nom = brouillon.nom
        corpsMetier = brouillon.corpsMetier
        contact = brouillon.contact
    }

    func appliquer(_ brouillon: EntrepriseBrouillon, autorisation: MutationChantier) {
        nom = brouillon.nom
        corpsMetier = brouillon.corpsMetier
        contact = brouillon.contact
    }
}
