# Architecture du Journal de chantier

La conception soumise retient SwiftUI, des ViewModels `@Observable`, des repositories SwiftData et des services iOS séparés. Les routes transportent des UUID et les repositories retrouvent les enregistrements dans leur état courant. Le tableau ci-dessous décrit le contrat de la première tranche.

## Projets et entreprises

| Type | Responsabilité |
| --- | --- |
| `Projet` | Modèle SwiftData. UUID stable, numéro, nom, client, adresse, coordonnées optionnelles. Porte le compteur de déficiences et les seuils d’intempérie du chantier. |
| `Entreprise` | Modèle SwiftData. UUID stable, nom, corps de métier et contact. Référentiel partagé par les présences et responsabilités. |
| `ProjetBrouillon`, `EntrepriseBrouillon` | Valeurs éditées dans un formulaire. L’annulation abandonne la valeur locale. |
| `PositionChantier` | Paire latitude et longitude. Les formulaires obtiennent cette valeur de la carte ou du service de localisation. |
| `ProjetRepository`, `EntrepriseRepository` | Contrats synchrones sur `@MainActor`. Les implémentations concrètes encapsulent un même contexte local. |

```swift
@MainActor protocol ProjetRepository {
    func listerProjets() throws -> [Projet]
    func projet(id: UUID) throws -> Projet?
    @discardableResult func enregistrerProjet(id: UUID?, brouillon: ProjetBrouillon) throws -> Projet
}

@MainActor protocol EntrepriseRepository {
    func listerEntreprises() throws -> [Entreprise]
    @discardableResult func enregistrerEntreprise(id: UUID?, brouillon: EntrepriseBrouillon) throws -> Entreprise
}
```

Le formulaire transmet le brouillon au ViewModel au moment de sauvegarder. Le repository contrôle les champs, retrouve le modèle si un UUID est fourni et appelle `save()`. En cas d’échec, il annule les mutations du contexte et remonte l’erreur. Le formulaire conserve sa saisie. Une sauvegarde réussie rafraîchit la liste.

## Invariants des tranches suivantes

- Le journal appartient à un chantier et représente un jour civil. Le repository contrôle la clé chantier/jour dans une opération synchrone. Les commandes d’écritures vérifient également la signature.
- Une présence référence une entreprise du référentiel. L’effectif est un entier positif ou nul. La météo est un ensemble de valeurs optionnelles intégré au journal.
- La déficience appartient à un chantier et désigne une entreprise. Une photo valide et des coordonnées sont nécessaires à sa création. Le numéro séquentiel est attribué et sauvegardé avec le compteur du chantier.
- La commande de transition charge l’état courant par UUID. Le cycle soumis va d’ouverte à corrigée, puis à vérifiée. Le retard est calculé à partir de l’échéance et du statut d’ouverture.
- L’API météo retourne une suggestion au ViewModel par `async throws`. Le ViewModel conserve les saisies modifiées pendant la requête. Le dépôt sauvegarde la météo validée lors de l’enregistrement du journal.
- Les photos et les signatures sont conservées dans le conteneur local. SwiftData conserve leurs références.

Le projet utilise `America/Toronto` par défaut et enregistre un identifiant IANA modifiable. « Utiliser le fuseau de l’appareil » copie l’identifiant courant. Les dates historiques restent des jours civils et ne doivent pas changer si l’appareil voyage ou si le chantier change de fuseau.
