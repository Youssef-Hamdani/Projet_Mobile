# Journal de chantier

Application iOS en français pour les surveillants de Construction Boréal inc. Chaque chantier regroupe les journaux de travaux, les présences et les déficiences. Les données et pièces restent dans le conteneur local de l’application.

## Lancer

Sur macOS, ouvrir `JournalDeChantier.xcodeproj`, sélectionner le schéma **JournalDeChantier** et un simulateur iPhone sous iOS 17 ou une version ultérieure, puis lancer avec ⌘R. Les tests s’exécutent avec ⌘U. Sur un appareil, l’autorisation de localisation est demandée au premier usage du bouton de position.

1. Créer une entreprise dans le répertoire et créer un projet. Pour la météo automatique, renseigner la position du chantier.
2. Dans le projet, ouvrir **Journal**, choisir une date, ajouter l’effectif et les travaux, puis enregistrer. Signer un brouillon rend son contenu immuable.
3. Dans **Déficiences**, créer une fiche avec une entreprise responsable, une échéance, une photo et une position. Une fiche ouverte doit passer par **Corrigée** avant **Vérifiée**.
4. Dans **Aperçu**, consulter les indicateurs et préparer un PDF à partager.

## Couverture et limites

- Niveau 1 dans la branche de développement. Gestion des projets et entreprises, journal, météo Open-Meteo et saisie manuelle, effectifs, déficiences avec état, recherche et filtres, PDF, stockage local et tests.
- Niveau 2 dans la branche de développement. Signature PencilKit avec verrouillage et tableau de bord avec seuils d’intempéries configurables.
- Le niveau 3 est hors du périmètre soumis.
- Open-Meteo et le chargement du fond de carte nécessitent une connexion. Le journal et la météo manuelle restent accessibles hors ligne.
- L’auteur a confirmé l’annulation de l’avis de modification par le professeur. La version exacte de Xcode utilisée à l’école reste à confirmer.

Voir la [matrice des exigences](docs/REQUIREMENTS.md) pour l’état de validation et le [guide oral](docs/ORAL_GUIDE.md) pour les flux et exercices.

## CI privée sur macOS

Authentifier GitHub CLI sur le dépôt de développement. Sur Windows, lancer les commandes suivantes depuis la racine du dépôt.

```powershell
.github/scripts/ios-ci.ps1 build -Ref feat/journal-mvp
.github/scripts/ios-ci.ps1 test -Ref feat/journal-mvp
.github/scripts/ios-ci.ps1 demo -Ref feat/journal-mvp
.github/scripts/ios-ci.ps1 status
gh run watch ID --exit-status
.github/scripts/ios-ci.ps1 logs -RunId ID
.github/scripts/ios-ci.ps1 report -RunId ID
```

La dernière commande récupère `ci-artifacts/ID/index.html`. Le workflow limite la durée du job macOS et réserve ses minutes avant le lancement. Les traces et captures sont conservées un jour sur GitHub.

## IPA iPhone

Le premier IPA Release non signé a été compilé pour un iPhone ARM64 avec le SDK `iphoneos`. Le téléchargement sous Windows utilise GitHub CLI. L’utilisateur signe et installe ensuite le paquet avec Sideloadly. [Exécution et IPA](https://github.com/Youssef-Hamdani/Projet_Mobile/actions/runs/47759614350)

```powershell
.github/scripts/ios-device.ps1 download -RunId 47759614350
.github/scripts/ios-device.ps1 build -Ref feat/journal-hardening
```

La commande `build` utilise le workflow dédié `ios-device.yml` après son enregistrement par GitHub depuis la branche par défaut. Les deux workflows partagent le budget et la file macOS.

En Debug, `--preview apercu`, `--preview journal` et `--preview deficiences` ouvrent les écrans sur un jeu synthétique. `--demo --reset-demo` repart d’un stockage de test vide. `--demo` seul conserve les données entre deux lancements. `--demo --export-demo` exporte les enregistrements de cette base via les repositories. Le mode ordinaire utilise un autre dossier.

## Suivi

[GitHub Projects](https://github.com/users/Youssef-Hamdani/projects/1) sert au suivi de développement. La migration vers GitLab est différée à la demande de l’auteur. [Écarts de conception](docs/ECARTS.md) · [Conception révisée en PDF](docs/CONCEPTION.pdf)
