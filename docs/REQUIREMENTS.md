# Matrice des exigences — Journal de chantier

**Sources.** É = énoncé original « Projet de session », pages imprimées. C = conception remise 1 avec maquettes, pages imprimées. La colonne « Preuve » distingue les contrôles automatisés, la vérification manuelle déclarée et les contrôles à documenter.

## Révision de référence

- **Automatisé.** Le commit `a5df45bff75cc74366486e4802dd3251bbeccfa2` a réussi **22 tests sur 22** (15 tests métier et d’intégration, 7 tests UI) sous Xcode 16.4, sur iPhone 16 Pro simulé sous iOS 18.5. La même exécution a produit et contrôlé l’IPA Release ARM64 pour iPhone. Les captures, les rapports PDF et le JSON de démonstration reposent sur des données synthétiques. [GitHub Actions 47769607760](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47769607760)
- **Manuel déclaré par l’auteur.** Application installée avec Sideloadly et testée sur son iPhone physique. Il déclare le périmètre fonctionnel complet et les essais corrects. Ses retours pendant le développement mentionnent la météo, le GPS et la saisie tactile de la signature. Le retour final est global et ne fournit pas de relevé daté par scénario. La CI et la vérification physique sont deux preuves distinctes.

## Exigences obligatoires

| Exigence | Source | Implémentation et preuve |
| --- | --- | --- |
| Créer, modifier et consulter les projets, choisir leur position par GPS ou carte | É p. 2 | `ProjetsView`, `PositionPicker`, `ProjetRepository`. XCTest UI crée et modifie un projet. L’auteur a confirmé le fonctionnement du GPS sur iPhone pendant les essais. |
| Un journal par projet et par jour, météo automatique et éditable, effectifs par entreprise et travaux libres | É p. 2–3 | `JournalViewModel`, `OpenMeteoService`, `enregistrerJournal`. Tests d’unicité et de présences, de protection météo et de persistance UI. Le service de la CI est simulé. L’auteur a confirmé le fonctionnement de la météo sur iPhone pendant les essais. |
| Déficience avec titre, description, gravité, responsable, échéance, photo et position, cycle ouverte → corrigée → vérifiée | É p. 2–3 | `DeficiencesProjetView`, dépôt et pièces. Le scénario UI crée la fiche, utilise une photo et une position synthétiques et passe par les deux transitions. Tests de photo obligatoire, échéance, numérotation et refus du saut. |
| Gérer les entreprises, avec nom, métier et contact | É p. 2 | Le scénario UI crée et modifie une entreprise et relit son identité. Les écritures sont contrôlées par le dépôt. |
| Rechercher et filtrer les déficiences par statut, gravité, entreprise et retard | É p. 2 | `DeficiencesProjetView.resultats` applique les filtres cumulables. Le retard est testé au niveau métier. La CI ne couvre pas chaque combinaison de filtres. |
| PDF partageable d’un journal et des déficiences du projet | É p. 2 | `RapportsProjetView`, `TableauProjetViewModel.preparerRapport`, `RapportPDFService`, Quick Look et `ShareLink`. XCTest vérifie la pagination et l’encre visible dans le PDF, puis les deux confirmations UI. Le compte rendu manuel ne détaille pas les destinations de partage testées. |
| Récupérer les données locales sans connexion | É p. 2–3 | SwiftData et pièces locales. Le scénario UI arrête puis relance l’app et retrouve les enregistrements et la photo. Essai physique dédié en mode avion non détaillé. |
| Tester les règles métier | É p. 2–3 | XCTest couvre l’unicité, les effectifs, le retard, la numérotation sans réutilisation, le cycle, les seuils et l’interdiction d’écrire après signature. |
| Swift et SwiftUI natifs, architecture et stockage justifiés, API asynchrone et capacité iOS | É p. 3 | MVVM pragmatique, SwiftData, URLSession, Core Location, MapKit, PhotosUI et PencilKit. Aucun package Swift tiers. |
| Code versionné sur GitLab | É p. 3, 6 | GitHub `main` est au commit testé. Migration GitLab différée par l’auteur. Acceptation d’un dépôt GitHub par l’enseignant non confirmée. |

## Périmètre choisi et décisions

| Élément | Source | État |
| --- | --- | --- |
| Signature tactile et verrouillage | É p. 2–3, C p. 4, 6, 8 | Un test UI trace et signe, puis vérifie le verrouillage. Le dépôt refuse les nouvelles écritures et le test PDF contrôle le tracé. L’auteur a confirmé avoir pu signer sur iPhone. |
| Tableau de bord du projet | É p. 2, C p. 6–8 | Aperçu avec le journal du jour, les déficiences ouvertes ou en retard et les intempéries. Tests de basculement du jour civil, de correction et de seuils. |
| MVVM pragmatique et stockage local | C p. 2–5 | Les vues et ViewModels passent par les contrats du dépôt. Associations UUID validées par le dépôt. Relation SwiftData inverse et cascade entre déficience et photos. |
| Fuseau par chantier et navigation | C p. 4–7 | Toronto par défaut et modifiable. Le raccourci copie le fuseau de l’appareil. Les onglets natifs remplacent le sélecteur des maquettes. Le parcours UI vérifie la protection du brouillon. |
| Autres fonctions de niveau 2 et niveau 3 | É p. 2, C p. 8 | Inspections, rappels, photos avant/après, carte de toutes les déficiences, plan annoté et OCR hors du périmètre retenu. |
| Analyse Android | É p. 5, C p. 8 | Comparaison documentée dans la conception finale. Une application Android ne fait pas partie de la remise. |

## Remise et preuves ouvertes

| Livrable | État |
| --- | --- |
| Conception finale, Écarts, README | [Conception PDF](CONCEPTION.pdf), [Écarts](ECARTS.md), [README](../README.md). Le PDF de conception inclut ses propres Écarts. |
| Avis de modification | L’auteur rapporte que l’enseignant l’a annulé. Aucun avis écrit distinct n’a été reçu et aucune intégration n’a été nécessaire selon ce retour. |
| Journal d’utilisation de l’IA | [Huit interactions significatives](ai-journal/) documentent les demandes, les décisions ou retours de l’auteur et les interventions de Codex. |
| Tableau de suivi et accès enseignant | GitHub Projects est le tableau actif choisi par l’auteur. Trello est conservé comme historique. L’accès enseignant et l’acceptation de la plateforme de remplacement restent à confirmer. |
| Entrevue | [Guide d’entrevue](ORAL_GUIDE.md). Démonstration et modification en direct sur un poste Xcode. La version exacte du poste de l’école reste inconnue. |
