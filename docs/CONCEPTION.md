---
title: "Journal de chantier"
subtitle: "Conception finale · Développement mobile · 420-C56-JO"
author: "Youssef Hamdani"
date: "7 décembre 2026"
lang: fr-CA
---

La [conception finale en PDF](CONCEPTION.pdf) présente les diagrammes mis en page et les captures de l’application. Les diagrammes ci-dessous décrivent la même révision fonctionnelle, `a5df45b`.

## 1. Périmètre et acteurs

Le surveillant de Construction Boréal inc. gère les projets et entreprises, prépare les journaux quotidiens, suit les déficiences et partage des rapports. Les dossiers et pièces sont conservés localement. Open-Meteo propose des données éditables. iOS fournit les cartes, la localisation, la photothèque, PencilKit et le partage.

Le niveau 1 comprend projets, journaux, entreprises, déficiences, recherche, rapports et persistance. Deux ajouts de niveau 2 ont été retenus. La signature protège le journal après enregistrement, tandis que les indicateurs réutilisent les données du projet. Les fonctions de niveau 3 sont hors du périmètre de remise.

## 2. Architecture et dépendances

```mermaid
flowchart TD
    A["App · JournalDeChantierApp et DependancesChantier"]
    U["Features · écrans et formulaires SwiftUI"]
    V["Features/Journal et Features/TableauDeBord · ViewModels"]
    R["Repositories · contrats et SwiftDataChantierRepository"]
    M["ModelContext · chantier.store"]
    P["Services · FichiersChantier et Pieces"]
    S["Services · OpenMeteoService et URLSession"]
    Q["Services · RapportPDFService et UIGraphicsPDFRenderer"]
    N["Services · ServiceLocalisation / Components · PositionPicker"]
    A --> U & R & P & S
    U --> V & R & N
    V --> R & S & P & Q
    R --> M & P
```

Voir la [carte du code](../CODEBASE_MAP.md) pour les dossiers du navigateur Xcode. Le diagramme du PDF décrit les mêmes responsabilités fonctionnelles.

Les écrans complexes utilisent des ViewModels `@Observable` et les formulaires courts transmettent leurs brouillons directement au dépôt. Les contrats de projet, entreprise, journal et déficience partagent une implémentation locale. Les vues et ViewModels passent par ces contrats. Les opérations d’écriture sont synchrones sur l’acteur principal, avec sauvegarde explicite et retour arrière en cas d’échec. Les setters protégés et `MutationChantier` réservent les opérations métier au dépôt. Les dossiers de validation Debug sont distincts du magasin ordinaire. Aucun package Swift tiers n’est utilisé.

## 3. Modèle de données

```mermaid
erDiagram
    Projet ||..o{ JournalChantier : "projetID"
    Projet ||..o{ Deficience : "projetID"
    JournalChantier ||..o{ Presence : "journalID"
    Entreprise ||..o{ Presence : "entrepriseID"
    Entreprise ||..o{ Deficience : "entrepriseID"
    Deficience ||--|{ PhotoDeficience : "relation inverse et cascade"
    JournalChantier ||--o| MeteoSaisie : "valeur intégrée"
```

| Type | Champs durables principaux |
| --- | --- |
| `Projet` | UUID, numéro, nom, client, adresse, position facultative, fuseau, seuils pluie/froid/chaleur, compteur de déficiences. |
| `JournalChantier` | UUID, `projetID`, `jour`, `cleProjetJour` unique, travaux, météo facultative, référence et date de signature. |
| `Presence` | UUID, `journalID`, `entrepriseID`, effectif. |
| `Entreprise` | UUID, nom, corps de métier, contact. |
| `Deficience` | UUID, `projetID`, `entrepriseID`, numéro séquentiel, titre, détails, gravité, échéance, coordonnées, statut et date de correction. |
| `PhotoDeficience` | UUID, chemin relatif, date d’ajout et inverse de la relation, déclaré optionnel. Au moins une photo existante est exigée à la création par le dépôt. |
| `MeteoSaisie` | Valeur Codable du journal. Température, précipitations, conditions, source et indicateur manuel. |

Les associations en pointillés sont des UUID contrôlés par le dépôt. La paire chantier–jour possède une clé unique. Toronto est le fuseau par défaut. Le réglage est modifiable et le raccourci de l’appareil en copie la valeur. Les fichiers de photo et de signature sont stockés sous `Pieces`. Les PDF sont produits à la demande dans le répertoire temporaire.

## 4. Journal et génération du rapport

```mermaid
sequenceDiagram
    actor S as Surveillant
    participant V as JournalProjetView
    participant VM as JournalViewModel
    participant D as JournalRepository
    participant M as MeteoService
    S->>V: Choisir le jour
    V->>VM: charger()
    VM->>D: Lire journal et présences
    D-->>VM: Enregistrement ou brouillon
    opt Météo à proposer et position connue
        VM->>M: obtenir(position, jour, fuseau)
        M-->>VM: Valeurs ou erreur
        VM->>VM: Vérifier l’identité de la demande et la saisie
    end
    S->>V: Enregistrer
    V->>VM: enregistrer()
    VM->>D: Valider, écrire et sauvegarder
    D-->>VM: Succès ou erreur avec retour arrière
```

La navigation attend une décision lorsque le brouillon a changé. En cas d’échec de la sauvegarde, le journal reste à l’écran. Une réponse météo obsolète est écartée. L’utilisateur confirme le remplacement des valeurs manuelles.

La signature enregistre d’abord le brouillon, écrit le tracé PencilKit et demande au dépôt d’inscrire la référence et l’horodatage. En cas d’échec après l’écriture du tracé, le ViewModel supprime la pièce créée. Le journal signé est immuable.

```mermaid
flowchart LR
    R["RapportsProjetView · préparation"] --> V["TableauProjetViewModel · blocs"]
    V --> D["Dépôts et pièces locales"]
    D --> V
    V --> P["RapportPDFService · PDF temporaire paginé"]
    P --> A["PDF prêt · Quick Look et ShareLink"]
```

Le journal PDF rassemble météo, effectifs, travaux et signature si disponible. Le registre des déficiences inclut les états, échéances, responsables, détails, coordonnées et photos. Le rendu utilise des traits noirs issus du tracé conservé. Les photos sont redimensionnées pour le rapport. L’export fonctionne depuis les données locales.

## 5. Cycle de déficience et navigation

```mermaid
stateDiagram-v2
    [*] --> Ouverte: création et sauvegarde
    Ouverte --> Corrigée: marquer corrigée
    Corrigée --> Vérifiée: marquer vérifiée
```

Une transition directe de Ouverte à Vérifiée est refusée. Le retard est calculé quand le jour d’échéance est passé et que la fiche reste ouverte. Le dépôt attribue le prochain numéro et sauvegarde la fiche avec le compteur. Une suppression conserve le compteur, applique la cascade aux photos et retire les fichiers sans autre référence après la sauvegarde.

```mermaid
flowchart TD
    P["Projets · NavigationStack"] --> C["ProjetSectionsView · TabView"]
    P --> E["Répertoire des entreprises"]
    C --> A["Aperçu"]
    C --> J["Journal"]
    C --> D["Déficiences"]
    A --> R["Feuille Rapports PDF"]
    J --> S["Feuille Signature"]
    D --> F["Liste, recherche et filtres"]
    F --> X["Détail / feuille d’ajout"]
```

L’aperçu privilégie le journal du jour et distingue les retards. Le journal présente d’abord la température et les précipitations, puis la modification et l’actualisation. Le choix de position garde le repère. Si le géocodage inverse aboutit, un libellé de lieu remplace les coordonnées dans l’interface de sélection.

## 6. Validation et portage Android

La révision `a5df45b` a réussi 22 tests automatisés avec Xcode 16.4 et iOS 18.5. Les tests couvrent les règles métier, les données retrouvées après relance, le brouillon, le geste de signature et les rapports. La CI a vérifié l’IPA Release ARM64. L’auteur déclare avoir testé le périmètre sur son iPhone physique. Le retour manuel est global. [Matrice des preuves](REQUIREMENTS.md)

Une application Android demanderait une interface Jetpack Compose et des adaptateurs pour la localisation, les médias, la signature et le partage. Kotlin Multiplatform pourrait mutualiser le calcul du jour civil, les seuils et les transitions après réécriture du métier. Les données, fichiers et autorisations resteraient propres à chaque plateforme. Préserver l’immuabilité et la disponibilité de la preuve de signature serait la principale contrainte.

## 7. Écarts et remise

Le passage de Trello à GitHub Projects et le maintien des associations UUID ont été décidés par l’auteur. Les différences d’interface et de rapport répondent à ses retours d’essai. Le dépôt GitLab et l’accès enseignant restent à traiter selon les exigences de remise. L’auteur rapporte que le professeur a annulé l’avis de modification. [Détail des écarts et responsabilités](ECARTS.md)
