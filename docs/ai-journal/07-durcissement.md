# Déploiement iPhone et intégrité du stockage

L’auteur a demandé de compiler d’abord l’application validée pour un iPhone sans signature et de poursuivre les corrections dans une branche séparée. Codex a préparé un IPA ARM64, puis ajouté un point d’entrée CI dédié. L’installation physique relève du test manuel de l’auteur.

Codex a présenté une migration SwiftData avec une suppression bloquée par l’historique et une vérification par étapes. L’auteur a choisi de garder les associations UUID dans cette version. Les références sont contrôlées dans les commandes du dépôt, et le code de lecture utilise des prédicats ciblés.
