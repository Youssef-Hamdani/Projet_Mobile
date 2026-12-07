# Carte du code — Journal de chantier

## Ordre de lecture

1. [JournalDeChantierApp](JournalDeChantier/App/JournalDeChantierApp.swift) ouvre la fenêtre, fixe la locale française et affiche une erreur si le stockage ne peut pas démarrer. [DependancesChantier](JournalDeChantier/App/DependancesChantier.swift) construit le schéma SwiftData, sélectionne le dossier, désactive la sauvegarde automatique et injecte le dépôt, le stockage des pièces et le service météo.
2. [ProjetsView](JournalDeChantier/Features/Projets/ProjetsView.swift) ouvre un projet par UUID. [ProjetSectionsView](JournalDeChantier/Features/Projets/ProjetSectionsView.swift) possède le ViewModel du journal, affiche les trois onglets et protège les brouillons lors d’une sortie.
3. [JournalProjetView](JournalDeChantier/Features/Journal/JournalProjetView.swift) transmet les actions à [JournalViewModel](JournalDeChantier/Features/Journal/JournalViewModel.swift). Lire ensuite [ChantierRepository](JournalDeChantier/Repositories/ChantierRepository.swift) et [JournalChantier](JournalDeChantier/Models/JournalChantier.swift) pour suivre une sauvegarde.
4. Parcourir [Déficiences](JournalDeChantier/Features/Deficiences/DeficiencesProjetView.swift), [Tableau de bord](JournalDeChantier/Features/TableauDeBord/TableauProjetViewModel.swift) puis [Rapports](JournalDeChantier/Features/Rapports/RapportsProjetView.swift). Ouvrir les tests métier et UI après avoir suivi ces flux.

## Dossiers dans Xcode

| Dossier | Responsabilité |
| --- | --- |
| **App** | Point d’entrée et assemblage des dépendances. |
| **Models** | Six entités SwiftData et brouillons associés. Les modèles portent leurs invariants et transitions. |
| **Domain** | `JourChantier` calcule une clé de jour civil. `MeteoSaisie` contient les valeurs et le calcul d’intempérie. |
| **Repositories** | Quatre contrats, une implémentation SwiftData et `MutationChantier`. Son constructeur `fileprivate` reste dans le fichier qui réalise les écritures. |
| **Services** | Pièces locales, Open-Meteo, localisation et moteur PDF. |
| **Features/Projets** | Catalogue, destination du projet, formulaire et coordination des onglets. |
| **Features/Entreprises** | Répertoire et formulaire d’entreprise. |
| **Features/Journal** | Écran, état d’édition et météo, feuille PencilKit. |
| **Features/Deficiences** | Liste et détail, recherche, filtres et formulaire de création. |
| **Features/TableauDeBord** | Écran d’aperçu, chargement et calcul des indicateurs. |
| **Features/Rapports** | Feuille de préparation et extension du ViewModel qui assemble les blocs et pièces du rapport. |
| **Components** | Sélecteur cartographique et libellé de position réutilisés par les formulaires. |
| **Debug** | Données et export synthétiques, compilés uniquement en Debug. |

## Suivre une sauvegarde

Le bouton **Enregistrer le brouillon** appelle `JournalViewModel.enregistrer()`. Il assemble un `JournalBrouillon` et appelle le contrat `JournalRepository`. `SwiftDataChantierRepository` valide le jour civil, les présences et le verrouillage, puis sauvegarde le journal et les présences dans le même `ModelContext.save()`. En cas d’échec il annule les mutations du contexte. Le ViewModel conserve la saisie. Le `ModelContext` est accessible depuis l’assemblage et le dépôt.

## Où intervenir

| Modification | Fichier |
| --- | --- |
| Règle du jour civil, seuils et retard | [JourChantier](JournalDeChantier/Domain/JourChantier.swift), [MeteoSaisie](JournalDeChantier/Domain/MeteoSaisie.swift) et [Deficience](JournalDeChantier/Models/Deficience.swift) |
| Protection du brouillon et réponses météo tardives | [ProjetSectionsView](JournalDeChantier/Features/Projets/ProjetSectionsView.swift) et [JournalViewModel](JournalDeChantier/Features/Journal/JournalViewModel.swift) |
| Tracé, verrouillage et nettoyage après échec | [SignatureJournalView](JournalDeChantier/Features/Journal/SignatureJournalView.swift), [JournalViewModel](JournalDeChantier/Features/Journal/JournalViewModel.swift) et dépôt |
| Contenu et mise en page des PDF | [Assemblage des blocs](JournalDeChantier/Features/Rapports/TableauProjetViewModel+Rapports.swift) et [RapportPDFService](JournalDeChantier/Services/RapportPDFService.swift) |
| Parcours de validation | [Tests métier](JournalDeChantierTests/SiteJournalStoreTests.swift) et [tests UI](JournalDeChantierUITests/JournalDeChantierUITests.swift) |
