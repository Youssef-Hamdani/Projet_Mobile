# Guide de l’entrevue

Préparer `JournalDeChantier.xcodeproj`, le schéma **JournalDeChantier** et un simulateur iPhone. La révision fonctionnelle testée sur iPhone est `a5df45b`. La CI utilise Xcode 16.4 et iOS 18.5. Refaire au moins le lancement sur le poste prévu pour l’entrevue, dont la version de Xcode reste inconnue.

Commencer par la [carte du code](../CODEBASE_MAP.md), puis ouvrir **App → DependancesChantier.swift**. Les vues, formulaires et ViewModels sont sous **Features**. Les écritures utilisent **Repositories → ChantierRepository.swift**.

## Déroulé de 15 minutes

| Durée | Démonstration |
| --- | --- |
| 2 min | Ouvrir un projet et présenter les onglets **Aperçu**, **Journal** et **Déficiences**. Distinguer son UUID, son numéro visible et son fuseau. |
| 4 min | Choisir un jour, présenter la météo et sa correction manuelle, ajouter un effectif, écrire les travaux et sauvegarder. Signer un journal de démonstration et constater le verrouillage. |
| 3 min | Ouvrir une déficience avec photo et position, passer de **Ouverte** à **Corrigée**, puis **Vérifiée**. Revoir les indicateurs dans **Aperçu**. |
| 3 min | Dans **Aperçu → Rapports**, préparer le PDF du journal signé et l’afficher. Suivre une opération jusqu’au dépôt, à la base et au répertoire des pièces. |
| 3 min | Expliquer une décision de conception et faire une petite modification dans Xcode avec une vérification ciblée. |

## Quatre chemins à savoir suivre

### Enregistrer ou quitter un brouillon

`JournalProjetView` appelle `JournalViewModel.enregistrer()`, qui construit un `JournalBrouillon`. Le contrat `JournalRepository.enregistrerJournal(id:projetID:jour:brouillon:)` est implémenté dans `SwiftDataChantierRepository`. Le dépôt valide le projet, le jour, les présences et le journal existant, puis remplace les présences et sauvegarde une seule fois. La clé `cleProjetJour` combine l’UUID du chantier et le jour civil, et porte un attribut d’unicité SwiftData. En cas d’échec, le dépôt appelle `rollback()` et le brouillon reste à l’écran.

Dans [ProjetSectionsView](../JournalDeChantier/Features/Projets/ProjetSectionsView.swift), la liaison du `TabView` passe par `demander(_:)` avant le changement d’onglet. Le ViewModel compare le brouillon à sa référence. **Enregistrer et continuer** déclenche la navigation uniquement si la sauvegarde réussit. Montrer `testEchecEnregistrementRefuseSortieEtConserveBrouillon` et `testJournalModifieDemandeConfirmationSectionEtRetour`.

### Charger une météo et signer

`JournalViewModel.charger()` lit le stockage puis demande, si nécessaire, une proposition à `MeteoService`. `OpenMeteoService` utilise `URLSession` pour demander la température moyenne, le cumul des précipitations et les conditions. Le ViewModel n’applique la réponse que si la demande correspond encore au jour, au projet et à la saisie. Expliquer le rôle de la confirmation avant de remplacer une valeur manuelle.

[SignatureJournalView](../JournalDeChantier/Features/Journal/SignatureJournalView.swift) reçoit un tracé de la toile PencilKit. `JournalViewModel.signer(_:)` enregistre le brouillon, dépose le fichier de tracé dans `Pieces` et appelle `signerJournal(id:reference:)`. Le dépôt contrôle l’existence du fichier et rend l’enregistrement immuable en inscrivant référence et horodatage. Une erreur après création de la pièce entraîne sa suppression par le ViewModel. Montrer `testJournalSigneRefuseTouteNouvelleEcriture` et `testSignerAvecUnTraceTactileEtVerrouillerLeJournal`.

### Faire évoluer une déficience

`DetailDeficience` envoie l’UUID et le prochain statut à `transitionDeficience(id:vers:)`. Le dépôt recharge l’état courant, appelle `Deficience.avancer(vers:autorisation:)` et sauvegarde. La transition directe **Ouverte → Vérifiée** échoue. `estEnRetard(a:fuseau:)` est utilisé également par le filtre et le tableau de bord. Le numéro visible provient du compteur du projet, qui avance lors de la création et ne recule pas lors d’une suppression.

### Générer et partager un PDF

`RapportsProjetView` affiche la progression et déclenche [TableauProjetViewModel.preparerRapport](../JournalDeChantier/Features/Rapports/TableauProjetViewModel+Rapports.swift). L’extension compose les blocs depuis les enregistrements et pièces locales. `RapportPDFService.produire` utilise le moteur PDF de UIKit pour mesurer le texte et paginer. Le chemin temporaire permet à Quick Look d’afficher le fichier et à `ShareLink` de le transmettre. Le PDF redessine les traits de la signature en noir pour le papier. Montrer `testRapportsPDFAvecSignaturePhotoEtPagination` et `testPreparationDesDeuxRapportsDonneUnResultatVisible`.

## Exercices de modification en direct

| Exercice | Où intervenir | Résultat à expliquer |
| --- | --- | --- |
| Changer le format du numéro affiché | `Deficience.numeroAffiche`, [Models/Deficience.swift](../JournalDeChantier/Models/Deficience.swift) | Numéro différent dans la liste et le PDF, compteur et UUID inchangés. |
| Modifier le seuil de pluie par défaut | `ProjetBrouillon.seuilPluieMM`, [Models/Projet.swift](../JournalDeChantier/Models/Projet.swift) | Valeur initiale différente pour un nouveau projet. Comparer une journée à la limite et au-dessus. |
| Ajuster le libellé quand une adresse ne peut être résolue | `LibellePositionChantier`, [Components/PositionPicker.swift](../JournalDeChantier/Components/PositionPicker.swift) | Le message change et le repère reste visible. Les coordonnées restent la valeur enregistrée. |

**Décisions à défendre.** Les formulaires courts utilisent leur état local, tandis que les flux asynchrones et les rapports utilisent des ViewModels. Les UUID stables permettent de recharger des objets à partir d’un identifiant. La vraie cascade SwiftData est réservée à la relation déficience–photos dans le schéma actuel. Toronto par défaut est réglable par chantier, et une date de journal demeure un jour civil enregistré. [Architecture](ARCHITECTURE.md) · [Preuves CI](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47769607760)
