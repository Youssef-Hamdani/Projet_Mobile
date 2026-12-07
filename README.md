# Journal de chantier

Application iOS en français pour les surveillants de Construction Boréal inc. Les projets, entreprises, journaux, présences et déficiences sont conservés sur l’appareil avec leurs pièces.

## Lancer dans Xcode

Sur macOS, ouvrir `JournalDeChantier.xcodeproj`, sélectionner le schéma **JournalDeChantier** et un simulateur iPhone sous iOS 17 ou une version ultérieure. Lancer avec ⌘R, puis exécuter les tests avec ⌘U. La validation de référence a tourné avec Xcode 16.4 et iOS 18.5.

1. Créer une entreprise, puis un projet. Renseigner la position du chantier par GPS ou sur la carte pour permettre le chargement de la météo.
2. Dans **Journal**, sélectionner un jour, ajuster la météo, ajouter les effectifs et renseigner les travaux. Enregistrer le brouillon. Une signature verrouille définitivement son contenu.
3. Dans **Déficiences**, ajouter une fiche avec photo, échéance, responsable et position. Les filtres sont regroupés sous **Filtres**. Faire passer une fiche ouverte par **Corrigée**, puis **Vérifiée**.
4. Dans **Aperçu**, voir le journal du jour et les indicateurs du projet. Ouvrir **Rapports**, préparer un PDF, puis choisir **Afficher le PDF** ou **Partager le PDF**.

## Périmètre et limites

- **Niveau 1.** Projets, entreprises, journaux quotidiens, météo automatique et modifiable, effectifs, travaux, déficiences, recherche et filtres, rapports PDF, persistance locale et tests métier.
- **Niveau 2.** Signature PencilKit avec verrouillage et tableau de bord avec jours d’intempéries cumulés. Le niveau 3 est hors du périmètre retenu.
- Les données et pièces locales restent consultables hors ligne. Open-Meteo, le géocodage inverse et les tuiles de carte peuvent nécessiter une connexion. La météo manuelle, le repère choisi et les coordonnées enregistrées restent utilisables.
- L’auteur rapporte l’annulation de l’avis de modification par l’enseignant. La version exacte de Xcode du poste scolaire n’est pas confirmée.

## Vérification et IPA

Le commit `a5df45b` a réussi **22 tests sur 22**. L’auteur rapporte avoir testé le périmètre fonctionnel sur son iPhone physique après installation avec Sideloadly. Le workflow a construit un IPA Release non signé pour ARM64. [Exécution GitHub Actions](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47769607760)

Sur Windows, depuis la racine, avec GitHub CLI authentifié sur le dépôt privé.

```powershell
.github/scripts/ios-ci.ps1 report -RunId 47769607760
.github/scripts/ios-ci.ps1 logs -RunId 47769607760
.github/scripts/ios-device.ps1 download -RunId 47769607760
```

Le rapport s’ouvre depuis `ci-artifacts/47769607760/index.html`. Les artefacts expirent selon la politique du workflow. L’IPA se signe et s’installe localement avec Sideloadly.

En Debug, `--preview apercu`, `--preview journal` et `--preview deficiences` ouvrent des écrans sur un jeu synthétique. `--demo --reset-demo` repart d’un magasin vide dédié. `--demo` conserve les données entre les lancements et `--demo --export-demo` relit les enregistrements via les dépôts pour produire le JSON de validation. Le lancement ordinaire utilise un autre dossier.

## Documentation et suivi

[Carte du code](CODEBASE_MAP.md) · [Conception finale en PDF](docs/CONCEPTION.pdf) · [Exigences et preuves](docs/REQUIREMENTS.md) · [Architecture](docs/ARCHITECTURE.md) · [Guide d’entrevue](docs/ORAL_GUIDE.md) · [Écarts](docs/ECARTS.md) · [Journal IA](docs/ai-journal/)

[GitHub Projects](https://github.com/users/Youssef-Hamdani/projects/1) sert au suivi actif. La migration GitLab et l’accès de l’enseignant ont été différés par l’auteur.
