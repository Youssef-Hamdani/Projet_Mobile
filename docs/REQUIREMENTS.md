# Matrice des exigences — Journal de chantier

Sources : **É** = `../Projet_IOS_Journal_de_chantier.pdf` (pages imprimées); **C** = `../20261127000134_Plan_conception_Journal_de_chantier_Remise1_MAQUETTES_MAJ-1.pdf` (pages imprimées); **C1** = conception initiale `../../remise1/Plan_conception_Journal_de_chantier_Remise1_FINAL.pdf`. La conception fournie porte encore la mention « version initiale »; elle n'est pas une preuve que les écarts finaux ont été documentés.

Constat initial fondé sur la lecture statique du dépôt le 6 décembre 2026 : squelette SwiftUI, liste et formulaire de journal en mémoire, données de démonstration, un test d'ajout et un test d'écran. Aucune compilation ni exécution sur simulateur n'a été effectuée pour cette matrice. « Absent » signifie non repéré dans les fichiers sources examinés, pas une validation par exécution.

## Obligatoire — énoncé

| Exigence | Source | État initial et vérification restante |
|---|---|---|
| Projets : créer, modifier, consulter numéro, nom, client, adresse; position par GPS ou carte | É p. 2 | Absent : seul un nom de chantier libre existe. Vérifier CRUD, coordonnées et permissions sur simulateur/appareil. |
| Un journal par projet et jour : météo automatique du chantier puis modifiable, effectifs par entreprise, travaux libres | É p. 2–3 | Partiel : résumé et météo sélectionnée manuellement, sans projet, date choisie, effectifs ni API. Vérifier unicité et récupération météo réelle. |
| Déficiences : titre, description, gravité, responsable, échéance, photo obligatoire, GPS et cycle ouverte → corrigée → vérifiée | É p. 2–3 | Absent. Vérifier champs, photo, localisation et transitions. |
| Entreprises : nom, métier, contact | É p. 2 | Absent; vérifier gestion et associations. |
| Recherche et filtres par statut, gravité, entreprise et retard | É p. 2 | Absent; vérifier les combinaisons et échéances. |
| PDF partageable d'un journal et de la liste des déficiences du projet | É p. 2 | Absent; vérifier contenu et partage. |
| Persistance locale hors ligne et récupération au lancement | É p. 1–3 | Absent : `SiteJournalStore` conserve un tableau en mémoire; vérifier redémarrage et utilisation hors ligne. |
| Règles métier et tests : journal unique, retard = échéance passée et non corrigée, saut ouverte → vérifiée interdit, numéro séquentiel par projet jamais réutilisé, seuils configurables d'intempéries | É p. 2–3 | Non couvertes. Test existant : ordre d'insertion seulement. Tester frontières, suppression, dates et concurrence. |
| Swift/SwiftUI natif; architecture vue en cours justifiée; stockage local justifié; service web asynchrone; capacité appareil; tests; GitLab; justifier les bibliothèques tierces | É p. 3 | SwiftUI présent statiquement. Autres éléments non démontrés dans le squelette; architecture et SwiftData retenus dans C p. 2. Exécution et dépôt GitLab à vérifier. |

## Engagements de conception

| Engagement | Source | État initial et vérification restante |
|---|---|---|
| Deux niveaux 2 retenus : signature et verrouillage immuable; tableau de bord avec déficiences ouvertes/en retard, état du journal du jour et jours d'intempéries | C p. 4, 6, 8; É p. 2 | Absents. Tester verrouillage dans tous les chemins d'écriture et calculs du tableau. L'énoncé vise au moins deux fonctionnalités niveau 2 pour une note élevée. |
| MVVM pragmatique : ViewModels `@Observable` pour écrans complexes; règles hors vues; repositories, services et injection; SwiftData; fichiers photos/signatures; Open-Meteo | C p. 2 | Non démontré : un `ObservableObject` en mémoire alimente directement la vue. Tout changement de décision relève du développeur et doit être justifié dans les écarts. |
| Projet → 0..* journaux et déficiences; présence journal–entreprise avec effectif ≥ 0; déficience → une entreprise responsable et 1..* photos; météo 0..1 par journal; compteur et seuils par projet | C p. 3 (diagramme), p. 4 | Absent; vérifier relations et invariants lors de la persistance. |
| Météo manuelle disponible hors ligne; réponse tardive ne remplace pas une correction; brouillon conservé si échec; date civile/fuseau et historique météo à préciser | C p. 4–5, 9 | Non démontré; vérifier par tests de service et de stockage, y compris créations rapprochées. |
| Navigation projets → tableau de bord → journaux/déficiences; scénarios météo et vérification; cycle signé immuable | C p. 5–7 | Absent dans le squelette. Maquettes de l'énoncé : exemples non obligatoires (É p. 4). |

## Facultatif et hors portée choisie

| Fonctionnalité | Source | Statut |
|---|---|---|
| Autres niveaux 2 : inspections, notifications, photos avant/après, carte géolocalisée | É p. 2 | Non retenus dans C p. 8; ne pas les présenter comme exigences individuelles obligatoires. |
| Niveau 3 : déficiences sur plan PDF ou OCR des bons de livraison, au maximum une | É p. 2; C p. 8 | Facultatif, aucune retenue. |
| Android / multiplateforme | É p. 5; C p. 8 | Analyse exigée, pas une application Android à réaliser; recommandation argumentée déjà présente dans la conception fournie. |

## Remise, suivi et points ouverts

| Livrable ou contrôle | Source | État |
|---|---|---|
| Code sur GitLab branche principale, compilation et exécution simulateur; README : niveaux réalisés, lancement, limites | É p. 6 | Non vérifié sur GitLab ni simulateur. README initial décrit un squelette et sa CI; inventaire de fonctionnalités et limites finales à actualiser. |
| Conception finale à jour : diagrammes, architecture, règles et couches, scénarios, navigation, analyse multiplateforme et section Écarts par rapport à remise 1 | É p. 5–6; C1 et C | Deux PDF fournis; la conception MAJ contient des maquettes actualisées, mais annonce encore une section Écarts future (C p. 9). Comparaison finale et justification restent à produire. |
| Avis de modification intégré et décrit avec les endroits modifiés | É p. 1, 6, 9 | L'énoncé annonce un avis ultérieur sans en donner la teneur. Aucun avis distinct trouvé dans l'inventaire local de `Mobile`; son contenu et son intégration restent à confirmer. Ne pas inventer son exigence. |
| Journal IA : 5 à 10 interactions significatives, demande, acceptation/refus/correction et motifs; compréhension personnelle à l'entrevue | É p. 3, 6 | C p. 9 promet le journal final; aucun journal détaillé repéré dans le dépôt initial. À compléter avec les interactions réelles. |
| Tableau Trello ou GitLab accessible à l'enseignant et tenu à jour; commits réguliers et branches | É p. 6 | C p. 8 mentionne 28 cartes; accès et état actuel non vérifiés. Historique Git/GitLab à examiner. |
| Entrevue individuelle de 15 minutes sur poste; expliquer code, flux, modification et décisions | É p. 6, 8–9 | Non vérifiable par lecture statique; l'étudiant doit pouvoir expliquer personnellement le travail. |

**Environnement scolaire :** le plan de cours `Mobile/plan_de_cours_mobile.pdf`, séquence iOS et ressources, nomme Xcode sans numéro de version. Le projet indique `CreatedOnToolsVersion = 16.0`, ce qui décrit son fichier et ne prouve pas la version installée à l'école. Confirmer sur le poste scolaire avant de conclure à la compatibilité.

**Décision de l'utilisateur pour les dates :** fuseau `America/Toronto` par défaut, modifiable par projet; proposer le fuseau actuel du système si ce choix peut rester stable. Tester l'unicité des jours civils, les changements de fuseau et les transitions d'heure d'été.
