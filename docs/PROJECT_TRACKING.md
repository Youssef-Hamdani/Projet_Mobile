# Suivi de migration Trello vers GitHub

- Dépôt privé [Youssef-Hamdani/Projet_Mobile](https://github.com/Youssef-Hamdani/Projet_Mobile)
- Projet privé [Projet Mobile — Journal de chantier (420-C56-JO)](https://github.com/users/Youssef-Hamdani/projects/1)
- Tableau historique [Journal de chantier | 420-C56-JO](https://trello.com/b/22L2Fgvd/journal-de-chantier-420-c56-jo)

Le projet GitHub #1 existait déjà, mais était privé, ouvert et vide (aucun dépôt lié, aucun élément). Il a été réutilisé pour éviter de créer un second projet. Le dépôt lui est maintenant lié. Il demeure privé et l’accès enseignant est différé. Les vues actives sont **Kanban** (toutes les issues par statut), **Démonstration orale** (filtre sur le jalon #1), **Remise finale** (jalon #2 sauf issues not planned), **Implémentation** et **Vérification** (filtres par étiquette). Les autres vues GitHub par défaut ont été conservées.

## Jalons

- **Démonstration orale fonctionnelle** — milestone #1; éléments P0-01 à P0-18.
- **Remise finale** — milestone #2, échéance du 7 décembre 2026 (Toronto); P0-19 à P0-23, P1-01 à P1-03 et R1-01/R1-02.

Les issues portent les estimations, dépendances, état source et liens Trello. Le champ Estimate et le statut du projet reprennent les valeurs Trello : À faire → Backlog, En cours → In progress, Terminé → Done. Les cartes « Terminé » (#24, #27) sont les deux issues fermées comme terminées; #18 et #20 sont également fermées, mais avec l’état « not planned » pour préserver l’annulation de l’avis.

## État GitHub actuel

Le PR brouillon [#29](https://github.com/Youssef-Hamdani/Projet_Mobile/pull/29) cite 18 issues d’implémentation. Les issues #5, #8, #11, #14, #17 et #19 restent **In progress** : elles exigent une validation manuelle (GPS/carte, météo réelle, photo/GPS, partage/PDF ou dessin de signature) et aucune exécution UI ne prouve encore leur fonctionnement. Les autres issues citées par le PR sont **In review** : #2, #3, #4, #6, #7, #9, #10, #12, #13, #16, #22 et #23. Cela ne signifie pas que le PR est fusionné ou que la vérification est terminée.

Restent **Backlog** : #1, #15, #21, #25, #26 et #28. Les issues #24 et #27 sont **Done** selon l’état Trello « Terminé ». Les issues #18 et #20 ont été fermées « not planned » après l’annulation rapportée par l’utilisateur; le champ Status du projet vaut **Not planned**, et leur état source Trello demeure visible dans leur corps et dans le tableau ci-dessus.

## Cartes et issues

| Issue GitHub | État Trello | Estimation | Dépendances | Jalon | Source |
|---|---|---:|---|---|---|
| [#1](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/1) P0-01 · Initialiser le projet Xcode et le dépôt GitLab | À faire | 2 h | Aucune dépendance précisée. | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/QaMRpWR0/5-p0-01-initialiser-le-projet-xcode-et-le-d%C3%A9p%C3%B4t-gitlab) |
| [#2](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/2) P0-02 · Modéliser le stockage local | En cours | 3 h | P0-01 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/7RQwJ2BF/2-p0-02-mod%C3%A9liser-le-stockage-local) |
| [#3](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/3) P0-06 · Implanter le journal unique et la sélection de date | À faire | 3 h | P0-03 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/lJlUdm6R/6-p0-06-implanter-le-journal-unique-et-la-s%C3%A9lection-de-date) |
| [#4](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/4) P0-07 · Saisir travaux, effectifs et météo manuelle | À faire | 3 h | P0-05 et P0-06 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/qks3ywH6/9-p0-07-saisir-travaux-effectifs-et-m%C3%A9t%C3%A9o-manuelle) |
| [#5](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/5) P0-04 · Choisir la position du chantier | À faire | 3 h | P0-03 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/VRav8ORe/10-p0-04-choisir-la-position-du-chantier) |
| [#6](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/6) P0-05 · Gérer les entreprises | À faire | 2 h | P0-02 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/pKIqVRu0/7-p0-05-g%C3%A9rer-les-entreprises) |
| [#7](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/7) P0-03 · Créer et modifier les projets | À faire | 3 h | P0-02 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/mR5TStIC/4-p0-03-cr%C3%A9er-et-modifier-les-projets) |
| [#8](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/8) P0-08 · Récupérer et proposer la météo Open-Meteo | À faire | 3 h | P0-07 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/hWoS4Vun/8-p0-08-r%C3%A9cup%C3%A9rer-et-proposer-la-m%C3%A9t%C3%A9o-open-meteo) |
| [#9](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/9) P0-09 · Configurer les seuils et calculer les intempéries | À faire | 2 h | P0-07 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/tCeztqxH/12-p0-09-configurer-les-seuils-et-calculer-les-intemp%C3%A9ries) |
| [#10](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/10) P0-10 · Construire le formulaire de déficience | À faire | 3 h | P0-03 et P0-05 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/Fo04Gojr/14-p0-10-construire-le-formulaire-de-d%C3%A9ficience) |
| [#11](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/11) P0-11 · Joindre les photos et capter le GPS | À faire | 3 h | P0-04 et P0-10 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/SCvCMKEI/11-p0-11-joindre-les-photos-et-capter-le-gps) |
| [#12](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/12) P0-13 · Appliquer le cycle de correction | À faire | 2 h | P0-12 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/iVDx3qla/13-p0-13-appliquer-le-cycle-de-correction) |
| [#13](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/13) P0-12 · Persister et numéroter les déficiences | À faire | 3 h | P0-11 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/zdRkcLpj/15-p0-12-persister-et-num%C3%A9roter-les-d%C3%A9ficiences) |
| [#14](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/14) P0-15 · Générer et partager le PDF du journal | À faire | 3 h | P0-07 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/QUAxqEwX/20-p0-15-g%C3%A9n%C3%A9rer-et-partager-le-pdf-du-journal) |
| [#15](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/15) P0-17 · Couvrir les règles métier et le stockage par des tests | À faire | 3 h | P0-08, P0-09 et P0-14 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/3yIYjh3e/19-p0-17-couvrir-les-r%C3%A8gles-m%C3%A9tier-et-le-stockage-par-des-tests) |
| [#16](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/16) P1-03 · Verrouiller les mutations après signature | À faire | 3 h | P1-02 et P0-15 | Remise finale | [Trello](https://trello.com/c/hNM8q2FK/21-p1-03-verrouiller-les-mutations-apr%C3%A8s-signature) |
| [#17](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/17) P1-02 · Capturer et persister la signature | À faire | 3 h | P0-07 | Remise finale | [Trello](https://trello.com/c/zTYhSCLG/25-p1-02-capturer-et-persister-la-signature) |
| [#18](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/18) P0-19 · Analyser l’avis de modification | À faire | 2 h | Aucune dépendance précisée. | Remise finale | [Trello](https://trello.com/c/cbE6erXN/24-p0-19-analyser-lavis-de-modification) |
| [#19](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/19) P0-16 · Générer et partager le PDF des déficiences | À faire | 2 h | P0-14 et P0-15 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/pjjOjfPW/18-p0-16-g%C3%A9n%C3%A9rer-et-partager-le-pdf-des-d%C3%A9ficiences) |
| [#20](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/20) P0-20 · Intégrer l’avis et documenter les écarts | À faire | 3 h | P0-19 | Remise finale | [Trello](https://trello.com/c/QbvjZVAR/23-p0-20-int%C3%A9grer-lavis-et-documenter-les-%C3%A9carts) |
| [#21](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/21) P0-23 · Répéter l’entrevue sur le code final | À faire | 2 h | P0-21 | Remise finale | [Trello](https://trello.com/c/nUmR7yM2/26-p0-23-r%C3%A9p%C3%A9ter-lentrevue-sur-le-code-final) |
| [#22](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/22) P1-01 · Afficher les indicateurs du tableau de bord | À faire | 2 h | P0-09 et P0-14 | Remise finale | [Trello](https://trello.com/c/IHJ1oaZk/22-p1-01-afficher-les-indicateurs-du-tableau-de-bord) |
| [#23](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/23) P0-14 · Rechercher, filtrer et détecter les retards | À faire | 2 h | P0-13 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/LJjq7iJe/16-p0-14-rechercher-filtrer-et-d%C3%A9tecter-les-retards) |
| [#24](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/24) R1-01 · P0 · Valider les choix de conception | Terminé | 1 h | Aucune dépendance précisée. | Remise finale | [Trello](https://trello.com/c/dqECBd98/1-r1-01-p0-valider-les-choix-de-conception) |
| [#25](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/25) P0-21 · Finaliser README, conception et dépôt GitLab | À faire | 2 h | Aucune dépendance précisée. | Remise finale | [Trello](https://trello.com/c/Om56DTG6/28-p0-21-finaliser-readme-conception-et-d%C3%A9p%C3%B4t-gitlab) |
| [#26](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/26) P0-18 · Vérifier le socle en mode avion | À faire | 2 h | P0-16 et P0-17 | Démonstration orale fonctionnelle | [Trello](https://trello.com/c/zeUfRspS/17-p0-18-v%C3%A9rifier-le-socle-en-mode-avion) |
| [#27](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/27) R1-02 · P0 · Remettre le PDF et donner accès à Charles | Terminé | 1 h | R1-01 | Remise finale | [Trello](https://trello.com/c/Dm1hod35/3-r1-02-p0-remettre-le-pdf-et-donner-acc%C3%A8s-%C3%A0-charles) |
| [#28](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/28) P0-22 · Tenir le journal d’utilisation de l’IA | À faire | 1 h | Aucune dépendance précisée. | Remise finale | [Trello](https://trello.com/c/qxSV4ve4/27-p0-22-tenir-le-journal-dutilisation-de-lia) |

## Séparation du travail et de la vérification

Les issues portent les étiquettes **implementation**, **verification** ou **documentation** pour séparer le travail. Le champ WorkType du projet reprend ces mêmes catégories sur les cartes. Les vérifications extraites des cartes restent à exécuter. Ne considérer aucune vérification comme exécutée du seul fait qu’elle figure dans une issue.

## Cycle de suivi

- **Backlog** : travail non commencé. Passez à **In progress** lorsqu’il commence.
- **In review** : implémentation poussée dans un PR; la revue ou les preuves restent à examiner. Les tâches dépendant d’une démonstration manuelle demeurent **In progress** jusqu’à cette vérification.
- **Done** : uniquement après fusion, CI verte et critères manuels requis consignés dans l’issue.
- **Not planned** : annulation explicite. Fermez avec raison `not_planned`, ajoutez l’étiquette `not-planned` et gardez la raison dans le corps de l’issue.

Pour consigner une preuve ou une décision, préparez-la dans un fichier Markdown puis ajoutez-la sans écraser l’historique : `gh issue comment 5 --repo Youssef-Hamdani/Projet_Mobile --body-file <chemin-vers-note.md>`.

Mise à jour de statut : utilisez le champ **Status** dans la carte du [projet](https://github.com/users/Youssef-Hamdani/projects/1). En CLI, récupérez l’ID de la carte par une lecture GraphQL `projectV2.items.nodes{id content{... on Issue{number title}}}`, puis exécutez `gh project item-edit --id <project-item-id> --project-id PVT_kwHOCrUgI84Bu5BZ --field-id PVTSSF_lAHOCrUgI84Bu5BZzhs7XX4 --single-select-option-id <option-id>`. Les options actuelles sont Backlog `f75ad846`, Ready `61e4505c`, In progress `47fc9ee4`, In review `df73e18b`, Done `98236657`, Not planned `de23ff46`.

## PR et exécutions CI

- [PR #29](https://github.com/Youssef-Hamdani/Projet_Mobile/pull/29) est ouvert en brouillon; ne considérer aucune de ses issues comme achevée.
- [Exécution 47752789923](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47752789923) a échoué après démarrage du simulateur : quatre tests UI ont échoué après un crash pendant `ModelContainer.__allocating_init` et un arrêt prématuré du démarrage des tests.
- [Exécution 47753936311](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47753936311) a aussi échoué. Le build atteint et lance le simulateur, mais `CoreData` ne peut pas matérialiser l’attribut `photoReferences` déclaré `Array<String>`; le test `testCreationModificationEtPersistanceSurDisqueIsole` échoue à l’assertion de la ligne 104 de `JournalDeChantierUITests.swift`. État vérifié à 05:11 UTC le 7 décembre 2026.

Après chaque changement, lisez l’état courant avec `gh pr view 29 --repo Youssef-Hamdani/Projet_Mobile` et `gh run view <run-id> --repo Youssef-Hamdani/Projet_Mobile`. Gardez les issues en **In progress** ou **In review** si la CI ou une démonstration requise n’a pas réussi.

Le tableau Trello ne fournissait pas de commentaires ni de checklists sur ces cartes; aucun n’a été omis lors de la migration.

## Historique des validations macOS

Le durcissement est suivi dans le [PR #30](https://github.com/Youssef-Hamdani/Projet_Mobile/pull/30). L’[exécution du durcissement](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47760612685) a passé 20 tests sur 20 et publié les deux exemples PDF. La [première compilation matérielle](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47759614350) a produit l’IPA ARM64 non signé à partir du socle validé.

Le commit `2a38ca2` a passé les 14 tests sur iPhone 16 Pro, iOS 18.5 et Xcode 16.4. Le scénario a relu les données et la photo après relance. Le rapport HTML, les captures, l’état JSON exporté et les diagnostics sont associés à la [CI finale du parcours](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47755260673) et à la [demande d’intégration](https://github.com/Youssef-Hamdani/Projet_Mobile/pull/29). Les vérifications manuelles de localisation, photothèque réelle, météo en direct, toile de signature et partage PDF restent distinctes.

## Révision fonctionnelle de remise

GitHub `main` et `feat/journal-device-polish` pointent vers `a5df45b`, qui a réussi **22 tests sur 22** sur simulateur et produit l’IPA Release ARM64. L’auteur rapporte avoir testé le périmètre fonctionnel sur iPhone physique. Le compte rendu manuel est global. Les vérifications détaillées du mode avion et du partage par destination restent distinctes de ce retour. [Preuves CI](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47769607760)

La remise suit l’[issue #25](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/25). Le transfert GitLab, l’accès enseignant au tableau et la répétition en Xcode restent ouverts.
