# Journal de chantier — instructions du projet

- Lire `docs/REQUIREMENTS.md` pour les exigences et `docs/ARCHITECTURE.md` pour les contrats.
- Garder SwiftUI et `@Observable` côté présentation. Les repositories encapsulent SwiftData et les services encapsulent le réseau et les capacités iOS.
- Écrire l’interface en français et conserver des identifiants d’accessibilité stables.
- Préserver iOS 17, la CI macOS existante et le plafond d’exécution. Regrouper les validations distantes.
- Utiliser GitHub Projects pour le suivi technique et GitLab pour la remise officielle. Conserver les liens de provenance Trello.
- Distinguer le code implémenté des comportements vérifiés et associer les preuves aux issues.
- Trois agents actifs au maximum, à un seul niveau. La personne responsable de l’intégration tient le projet Xcode et les points d’entrée. Respecter la propriété annoncée des fichiers.
- Documenter les décisions humaines et les preuves observées. Obtenir une décision pour tout écart conséquent par rapport à la conception soumise.
