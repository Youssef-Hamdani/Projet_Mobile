# Guide de l’entrevue

## Démonstration en 15 minutes

1. **2 min — ouvrir le projet.** Montrer le schéma Xcode et le simulateur. Ouvrir le répertoire des entreprises. Créer un chantier et expliquer son UUID, son numéro métier et son fuseau.
2. **4 min — journal et persistance.** Ajouter une entreprise à l’effectif, écrire les travaux et sauvegarder. Rouvrir le même jour et vérifier qu’il s’agit du même journal. Signer un brouillon et observer le verrouillage. Expliquer où la commande d’écriture vérifie la signature.
3. **4 min — déficience.** Consigner un défaut avec photo, échéance, responsable et position. Passer de l’état ouvert à corrigé, puis vérifié. Montrer la mise à jour des indicateurs et préparer un rapport PDF.
4. **3 min — architecture.** Suivre un flux jusqu’aux fichiers et montrer le test qui protège une règle.
5. **2 min — modification en direct.** Choisir l’un des exercices ci-dessous et réexécuter son test.

## Tracer la sauvegarde d’un journal

Dans `JournalProjetView.swift`, le bouton **Enregistrer le brouillon** appelle `JournalViewModel.enregistrer()`. Le modèle de présentation transforme les champs météo et les effectifs en `JournalBrouillon`. Le dépôt valide l’entreprise et l’effectif, retrouve le journal par UUID du chantier et jour civil, puis contrôle le verrouillage.

`SwiftDataChantierRepository.enregistrerJournal` enregistre le journal et ses présences ensemble avec `ModelContext.save()`. Une erreur de sauvegarde annule l’opération et remonte au ViewModel, qui conserve la saisie à l’écran. Le bouton désactivé du journal signé sert à l’ergonomie. Le contrôle du dépôt protège aussi les autres chemins d’écriture.

## Tracer une réponse météo

Le ViewModel charge d’abord le journal local. Pour une nouvelle date avec une position de chantier, il appelle `MeteoService.obtenir(position:jour:fuseau:)`. `OpenMeteoService` demande à l’API une journée dans le fuseau choisi, puis décode la température moyenne, les précipitations et le code météo. Le ViewModel compare la date et la saisie à leur état au départ de la requête. La réponse peut préremplir les champs si ces valeurs sont restées stables. La sauvegarde du journal est possible hors connexion.

## Tracer une transition de déficience

Le détail demande à `SwiftDataChantierRepository.transitionDeficience(id:vers:)` de retrouver la fiche. Le dépôt lit le statut actuel et n’accepte que les deux transitions consécutives. `estEnRetard(a:fuseau:)` compare les jours civils et exclut les statuts corrigés et vérifiés. Le tableau de bord et le filtre utilisent la même règle.

## Exercices réalisables dans Xcode

| Exercice | Où intervenir | Vérification |
| --- | --- | --- |
| Abaisser le seuil de pluie par défaut | `ProjetBrouillon.seuilPluieMM` dans `ChantierModels.swift` | Créer un projet et constater le seuil dans son formulaire. Passer un jour à ce seuil, puis au-dessus. |
| Modifier l’affichage des numéros de déficience | `Deficience.numeroAffiche` dans `ChantierModels.swift` | Comparer la nouvelle présentation en liste. Le compteur et les UUID ne changent pas. |
| Changer la précision des coordonnées affichées | `PositionPicker.swift` | Ouvrir la carte et placer un repère. Vérifier les décimales dans l’interface. |

Le rapport CI sert à retrouver les écrans, résultats XCTest et données synthétiques d’une révision précise. L’entrevue reste une démonstration sur le projet ouvert dans Xcode.

## Exercices de robustesse

- Modifier le journal, puis choisir un autre jour ou revenir aux projets. Expliquer comment `ProjetSectionsView` attend l’issue de `JournalViewModel.enregistrer()` avant de naviguer.
- Entrer une température manuelle et actualiser la météo. Expliquer le rôle de la confirmation, puis les conditions qui rendent une réponse réseau obsolète.
- Suivre la préparation du PDF depuis le tableau de bord. `RapportPDFService` pagine le texte et dessine les pièces récupérées localement. Les pièces indisponibles peuvent être signalées dans le rapport.
