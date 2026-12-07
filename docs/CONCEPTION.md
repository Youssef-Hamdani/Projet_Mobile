---
title: "Journal de chantier"
subtitle: "Conception révisée · Développement mobile · 420-C56-JO"
author: "Youssef Hamdani"
date: "7 décembre 2026"
lang: fr-CA
---

## 1. Périmètre et acteurs

Le surveillant de Construction Boréal inc. prépare le journal de chaque chantier, identifie les entreprises présentes, saisit leurs effectifs et rend compte des travaux. Il documente et suit les déficiences, puis partage un journal ou le registre des déficiences en PDF. L’application fonctionne avec une base et des pièces locales. Open-Meteo fournit une proposition éditable quand la position du projet et le réseau sont disponibles.

| Acteur ou système | Action et résultat |
| --- | --- |
| Surveillant | Gère les projets et entreprises, renseigne le journal, suit les déficiences et consulte les indicateurs. |
| Open-Meteo | Répond à une requête asynchrone portant sur une position, une date et un fuseau. |
| iOS | Fournit la carte, la position autorisée, la photothèque, la toile de signature et le partage d’un PDF. |

Le niveau 1 couvre les flux essentiels hors ligne. Le tableau de bord et la signature avec verrouillage sont les deux choix de niveau 2. La signature protège l’intégrité du journal; les indicateurs exploitent les données déjà tenues chaque jour. Aucun scénario de niveau 3 n’a été retenu.

## 2. Architecture et dépendances

```text
JournalDeChantierApp
  └── DependancesChantier
      ├── SwiftDataChantierRepository ── ModelContext ── magasin local
      ├── OpenMeteoService ── URLSession ── Open-Meteo
      └── FichiersChantier ── conteneur local

Vue SwiftUI ── intention ── ViewModel @Observable ── contrat du dépôt
Vue SwiftUI ── formulaire court ── contrat du dépôt
```

Les vues possèdent leur état d’interface et utilisent des UUID pour retrouver les fiches. Les formulaires courts maintiennent une valeur d’édition locale. Les ViewModels sont réservés aux écrans qui coordonnent plusieurs opérations ou états. `JournalViewModel` gère chargement, édition, météo et signature. Le tableau de bord lit plusieurs dépôts et compose les indicateurs et le texte des rapports.

Les dépôts encapsulent SwiftData et centralisent la validation et les écritures, y compris les gardes utilisées par plusieurs écrans. Toutes les commandes d’écriture sont synchrones sur l’acteur principal et appellent explicitement `save()`. Les services séparent le stockage des pièces, le réseau, la localisation et le rendu PDF. L’application n’ajoute aucune bibliothèque Swift tierce.

## 3. Modèle de données

| Type Swift | Données durables | Liens |
| --- | --- | --- |
| `Projet` | UUID, numéro, nom, client, adresse, position éventuelle, fuseau, seuils et prochain numéro | 0..* journaux et 0..* déficiences par UUID |
| `JournalChantier` | UUID, projet, jour civil, travaux, météo, référence et date de signature éventuelles | 1 projet, 0..* présences, 0..1 météo intégrée |
| `Presence` | UUID, ID du journal, ID de l’entreprise, effectif | 1 journal et 1 entreprise |
| `Entreprise` | UUID, nom, corps de métier et contact | 0..* présences et 0..* déficiences |
| `Deficience` | UUID, projet, numéro local, titre, détails, gravité, échéance, position, statut et date de correction | 1 projet, 1 entreprise responsable et au moins 1 référence de fichier photo |
| `PhotoDeficience` | UUID, chemin relatif du fichier et date d’ajout | 1 déficience, suppression en cascade |
| `MeteoSaisie` | Température, précipitations, conditions, source et indication de modification | Valeur dans le journal |

Les fichiers locaux sont identifiés par un nom relatif. La clé unique d’un journal combine l’UUID du chantier et son jour civil. Un fuseau appliqué de manière stable par chantier permet de calculer ce jour sans dépendre des déplacements de l’appareil.

## 4. Collaborations et cycles de vie

### Ouverture et enregistrement du journal

```text
Surveillant → JournalProjetView → JournalViewModel → JournalRepository
                                                      │
                               chargé ou brouillon ←─┘
                                   │
        Suggestion météo ← Open-Meteo ← OpenMeteoService ← ViewModel
                                   │
     Enregistrer → validation du jour, des présences et de la signature
                                   │
                           SwiftData.save()
```

Le ViewModel compare la date, l’identifiant de la requête et les champs saisis avant d’appliquer une réponse. L’utilisateur peut corriger ces valeurs ou continuer sans réseau. Le flux de signature sauvegarde le brouillon, crée la pièce PencilKit puis demande au dépôt de verrouiller le journal. En cas d’échec, la pièce nouvellement écrite est supprimée. Un journal signé ne peut plus être modifié.

### Déficience et vérification

```text
Surveillant → Déficiences → DeficienceRepository → Modèle courant
                                      │
                 Ouverte ── corriger ──→ Corrigée ── vérifier ──→ Vérifiée
                                      │
                                 SwiftData.save()
```

La création valide l’entreprise, la position et les pièces avant d’insérer la fiche. Le compteur du chantier et la fiche sont sauvegardés dans la même opération. Vérifier une fiche ouverte échoue dans le dépôt. Le retard compare les jours civils du chantier et concerne les déficiences ouvertes. Les journées d’intempéries proviennent des valeurs sauvegardées et des seuils configurables du projet.

## 5. Navigation et validation

Le catalogue ouvre le détail d’un chantier dans une pile de navigation. Le contrôle segmenté donne accès à **Aperçu**, **Journal** et **Déficiences**. Le répertoire d’entreprises et les formulaires s’ouvrent en feuilles. L’aperçu reprend les compteurs et les actions rapides des maquettes. La section Déficiences expose les filtres, le détail et l’action permise par l’état courant.

| Règle | Point de contrôle | Vérification prévue |
| --- | --- | --- |
| Un journal par projet et par date | Clé unique et opération du dépôt | Un même jour dans deux projets et mise à jour de la même clé |
| Présence et effectif valides | Dépôt du journal | Entreprise inconnue, doublon et effectif négatif |
| Retard et transitions | Modèle et dépôt des déficiences | Borne de l’échéance, correction, saut interdit |
| Numéro jamais réutilisé | Compteur dans `Projet` | Suppression d’une fiche suivie d’une création |
| Seuils d’intempérie | `MeteoSaisie` et seuils du projet | Valeurs absentes, égalité et franchissement |
| Journal signé immuable | Dépôt du journal | Nouveau changement et nouvelle signature refusés |

Le scénario UI part d’un magasin de test vide, interagit avec les formulaires réels, relance l’app et vérifie les données retrouvées. Le mode d’aperçu prend des captures sur des données synthétiques. La preuve d’exécution et la révision testée sont dans le rapport de CI. Les parcours qui exigent le réseau ou une capacité réelle restent distingués des fixtures.

## 6. Portage Android

Deux interfaces natives SwiftUI et Jetpack Compose répondraient aux conventions de chaque plateforme. Kotlin Multiplatform pourrait partager les règles de date, de retard, de signature et de cycle des déficiences après leur migration en Kotlin. Les écrans, autorisations, persistance, carte, capture des médias et partage PDF demanderaient des adaptateurs propres à chaque plateforme. Le cas le plus délicat serait la signature, car la saisie du tracé et la conservation de sa preuve doivent maintenir la même règle d’immuabilité.

## 7. Écarts et remise

- **Suivi.** GitHub Projects est le tableau actif selon le choix de l’auteur. Il reprend le contenu utile du tableau Trello historique. L’accès enseignant et la migration du code vers GitLab sont différés sur demande de l’auteur.
- **Jour civil.** La conception laissait le fuseau ouvert. Toronto est le défaut retenu avec un réglage par chantier. Le raccourci de l’appareil copie son identifiant de fuseau au moment du choix.
- **Pièces.** Le modèle photo enregistre la date d’ajout du fichier. Son contenu et celui de la signature restent à part dans le conteneur.
- **Avis de modification.** Selon la confirmation de l’auteur du 7 décembre, le professeur a annulé l’avis. Aucun changement fonctionnel lié à l’avis n’est inclus.

La matrice des exigences, le journal d’usage de l’IA, le guide d’entrevue et les indications de lancement sont conservés avec le code.
