# Matrice des exigences — Journal de chantier

Sources : **É** = `../Projet_IOS_Journal_de_chantier.pdf` (pages imprimées); **C** = `../20261127000134_Plan_conception_Journal_de_chantier_Remise1_MAQUETTES_MAJ-1.pdf` (pages imprimées); **C1** = conception initiale `../../remise1/Plan_conception_Journal_de_chantier_Remise1_FINAL.pdf`. La conception fournie porte encore la mention « version initiale »; elle n'est pas une preuve que les écarts finaux ont été documentés.

Le prototype initial ne gérait qu’une liste de journaux en mémoire. La branche de développement implémente les flux ci-dessous. Les preuves de compilation et d’exécution sont attachées à la [demande d’intégration](https://github.com/Youssef-Hamdani/Projet_Mobile/pull/29); la mention « implémenté » décrit le code.

Le commit `2a38ca2` a obtenu **14 tests réussis sur 14**. Le scénario UI crée et modifie un projet et une entreprise, enregistre un journal avec présence, corrige puis vérifie la déficience, relance l’application et retrouve la fiche ainsi que sa photo. Le rapport contient aussi trois aperçus synthétiques et le JSON relu depuis le stockage. [Exécution et artefacts](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47755260673)

## Obligatoire — énoncé

| Exigence | Source | Implémentation et vérification |
|---|---|---|
| Projets : créer, modifier, consulter numéro, nom, client, adresse, position par GPS ou carte | É p. 2 | `ProjetsView`, `PositionPicker`, dépôt. Création et édition couvertes par scénario UI. Carte et permission à vérifier avec un simulateur ou appareil configuré. |
| Un journal par projet et jour, météo automatique et modifiable, effectifs par entreprise, travaux libres | É p. 2–3 | `JournalProjetView`, `OpenMeteoService`, dépôt. Tests métier et scénario UI avec service de test. Vérifier Open-Meteo en direct et le retour hors ligne. |
| Déficiences : titre, description, gravité, responsable, échéance, photo obligatoire, GPS et cycle ouverte → corrigée → vérifiée | É p. 2–3 | `DeficiencesProjetView`, dépôt, Pièces. Scénario UI avec photo et position synthétiques. Tester aussi PhotosPicker et la position réelle. |
| Entreprises : nom, métier, contact | É p. 2 | Répertoire et dépôt. Scénario UI de création puis édition. |
| Recherche et filtres par statut, gravité, entreprise et retard | É p. 2 | Liste des déficiences et calcul de retard partagé. Tester les combinaisons de filtres dans l’application. |
| PDF partageable d'un journal et de la liste des déficiences du projet | É p. 2 | `RapportPDFService` et `ShareLink`. Vérifier le contenu rendu et le partage dans iOS. |
| Persistance locale hors ligne et récupération au lancement | É p. 1–3 | SwiftData et fichiers locaux. Scénario d’arrêt et de relancement sur un magasin de test; essai en mode avion à effectuer. |
| Règles et tests : journal unique, retard, saut de statut interdit, numérotation jamais réutilisée, seuils configurables | É p. 2–3 | Tests unitaires de dépôt et de modèle. Les seuils se modifient dans le formulaire de projet. |
| Swift/SwiftUI natif, architecture d’un cours et stockage justifiés, service web asynchrone, capacité iOS, tests, GitLab, justification des bibliothèques tierces | É p. 3 | SwiftUI, MVVM, SwiftData, URLSession, Core Location, PhotosUI. Aucun package tiers. Migration GitLab différée. |

## Engagements de conception

| Engagement | Source | Implémentation et vérification |
|---|---|---|
| Deux niveaux 2 retenus : signature et verrouillage, tableau de bord avec compteurs et journal du jour | C p. 4, 6, 8; É p. 2 | PencilKit, vérification d’écriture dans le dépôt et calculs de l’aperçu. Confirmer la signature réelle avec le simulateur. |
| MVVM pragmatique, repositories, services, injection, fichiers locaux et Open-Meteo | C p. 2 | Point d’entrée `DependancesChantier`, ViewModels observables pour le journal et le tableau de bord. Voir [architecture](ARCHITECTURE.md). |
| Relations projet, journal, présence, entreprise, déficience et pièces | C p. 3–4 | UUID pour les références. Météo intégrée au journal, fichiers photo référencés dans la déficience. |
| Météo manuelle, protection contre une réponse tardive, conservation du brouillon, date civile et historique | C p. 4–5, 9 | Garde du ViewModel sur la date, la requête et les valeurs courantes. Toronto modifiable par chantier. Axe de vérification manuelle pour l’API et le mode avion. |
| Navigation projets → tableau de bord → journaux/déficiences et cycle signé immuable | C p. 5–7 | NavigationStack, sélecteur par projet et feuilles de saisie. Aperçus synthétiques du tableau, du journal et des déficiences. |

## Facultatif et hors portée choisie

| Fonctionnalité | Source | Statut |
|---|---|---|
| Autres niveaux 2 : inspections, notifications, photos avant/après, carte géolocalisée | É p. 2 | Non retenus dans C p. 8; ne pas les présenter comme exigences individuelles obligatoires. |
| Niveau 3 : déficiences sur plan PDF ou OCR des bons de livraison, au maximum une | É p. 2; C p. 8 | Facultatif, aucune retenue. |
| Android / multiplateforme | É p. 5; C p. 8 | Analyse exigée, pas une application Android à réaliser; recommandation argumentée déjà présente dans la conception fournie. |

## Remise, suivi et points ouverts

| Livrable ou contrôle | Source | État |
|---|---|---|
| Code sur GitLab branche principale, compilation et exécution simulateur, README | É p. 6 | Développement sur GitHub privé, transfert GitLab différé par l’auteur. README actualisé. |
| Conception finale à jour et section Écarts | É p. 5–6; C1 et C | [Conception PDF révisée](CONCEPTION.pdf) et [écarts](ECARTS.md). |
| Avis de modification intégré et décrit | É p. 1, 6, 9 | L’auteur a confirmé son annulation par le professeur le 7 décembre. Aucune nouvelle exigence à implanter. |
| Journal IA : 5 à 10 interactions significatives | É p. 3, 6 | Six entrées de travail documentées dans [ai-journal](ai-journal/). |
| Tableau Trello ou GitLab accessible à l'enseignant et tenu à jour, commits réguliers et branches | É p. 6 | GitHub Projects est le suivi actif choisi par l’auteur. Les 28 cartes Trello ont été importées. Accès enseignant différé. |
| Entrevue individuelle de 15 minutes sur poste; expliquer code, flux, modification et décisions | É p. 6, 8–9 | Non vérifiable par lecture statique; l'étudiant doit pouvoir expliquer personnellement le travail. |

**Environnement scolaire.** Le plan de cours `Mobile/plan_de_cours_mobile.pdf` nomme Xcode sans version. Le chapitre 8 fait référence à Xcode 26 pour l’isolation de l’acteur principal des nouveaux projets Swift. Le chapitre 12 présente les repositories et l’injection des sources; le chapitre 11 présente `@Observable` et `NavigationStack`. Le projet cible iOS 17. La CI a sélectionné Xcode 16.4 (16F6) et un iPhone 16 Pro sous iOS 18.5. La version du poste scolaire reste inconnue. [Inventaire CI](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47752789923/job/146409312790)

**Décision de l'utilisateur pour les dates :** fuseau `America/Toronto` par défaut, modifiable par projet; proposer le fuseau actuel du système si ce choix peut rester stable. Tester l'unicité des jours civils, les changements de fuseau et les transitions d'heure d'été.

## Vérifications de durcissement

| Point | Nature | Vérification |
| --- | --- | --- |
| Protection du brouillon et de la météo manuelle | Fiabilité des parcours de journal, É p. 2 et C p. 4–5 | Test UI de la confirmation de navigation et service météo contrôlable dans les tests du ViewModel. |
| Invariants et retards | Obligatoire, É p. 2–3 | Dépôt à écritures contrôlées. Tests des mutations signées, de la numérotation, des transitions et du basculement du jour civil. |
| PDF partageables | Obligatoire, É p. 2 | Contrôler le contenu avec PDFKit, dont le texte long et sa pagination. Le partage système reste à tester sur l’appareil. |
| Tracé de signature et photographies intégrés aux PDF | Amélioration de présentation | Exemples synthétiques générés depuis les pièces locales et joints à l’exécution CI. |
| IPA iPhone Release sans signature | Outillage de déploiement | Compilation, intégrité de l’archive et exécutable ARM64 iOS vérifiés. Signature et installation physiques à confirmer. [Exécution du socle](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47759614350) |

La migration des associations UUID en relations SwiftData a été différée par décision de l’auteur. Les références UUID et la clé d’unicité du journal restent en place.

Le commit `06ffe99` a réussi **20 tests sur 20** sur le simulateur iOS. Les deux PDF ont été récupérés, ouverts et vérifiés. Le journal de test comprend trois pages avec un tracé de signature intégré. Le rapport de déficiences comprend une page avec une photo intégrée. [Rapport et artefacts CI](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47760612685)
