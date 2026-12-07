# Écarts de remise et accès au suivi

## Outil de suivi exigé et outil autorisé

L’énoncé de remise demande un tableau Trello ou GitLab accessible à l’enseignant (voir la matrice [REQUIREMENTS.md](REQUIREMENTS.md), « Remise, suivi et points ouverts », source É p. 6). La décision explicite de l’utilisateur est d’utiliser exclusivement GitHub et de migrer le tableau Trello vers le dépôt privé [Projet_Mobile](https://github.com/Youssef-Hamdani/Projet_Mobile).

Le projet GitHub est privé et lié au dépôt. La source [Trello](https://trello.com/b/22L2Fgvd/journal-de-chantier-420-c56-jo) est conservée en lecture seule. L’utilisateur a différé la migration vers GitLab; aucun dépôt GitLab n’a été créé. Aucun accès GitHub à l’enseignant n’a été demandé ni accordé; la visibilité de l’enseignant est différée à sa demande.

## Conséquence à traiter avant la remise

La remise ne démontre pas encore l’accès enseignant exigé par l’énoncé. L’utilisateur a explicitement différé la visibilité de l’enseignant et la migration GitLab. Aucun nom de compte enseignant n’a été fourni ou confirmé et aucune invitation n’a été envoyée. L’acceptation de GitHub comme remplacement de Trello/GitLab n’est pas établie.

## Avis de modification annulé

L’utilisateur rapporte que le professeur a annulé l’avis de modification. Aucun avis n’a été joint ou reçu. Les issues [#18](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/18) (analyse) et [#20](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/20) (intégration) sont fermées avec l’état GitHub « not planned », avec cette raison consignée. Aucun travail d’intégration d’un avis n’est prévu. La documentation générale des écarts demeure dans cette page et l’issue [#25](https://github.com/Youssef-Hamdani/Projet_Mobile/issues/25).

## Import

Les 28 cartes Trello ont été importées comme issues GitHub avec noms, descriptions, estimations, dépendances, liens source et états. Les issues ont ensuite été classées selon le PR de démonstration et les éléments à vérifier manuellement; le détail figure dans [PROJECT_TRACKING.md](PROJECT_TRACKING.md). La migration n’a modifié ni archivé ni supprimé les cartes Trello; la source reste l’historique.

## Durcissement du 7 décembre

L’auteur a choisi de conserver les associations UUID pour cette version. La relation SwiftData entre une déficience et ses photos reste en place. Le scénario de migration envisagé conserverait les UUID et la clé chantier/jour, relierait les anciens enregistrements en plusieurs étapes et vérifierait l’absence de références orphelines avant tout retrait de colonne. La suppression d’un chantier ou d’une entreprise resterait bloquée en présence d’historique, et les fichiers de signature et de photo conserveraient leurs chemins. Aucun changement de schéma relationnel ni action de suppression supplémentaire n’a été introduit.

Les confirmations de navigation du journal, la protection de la météo manuelle et l’actualisation des indicateurs renforcent les parcours déjà prévus. Le rapport partageable d’un journal et celui des déficiences sont obligatoires. L’inclusion du tracé de signature et des photos dans ces PDF améliore leur présentation et complète les pièces déjà stockées.

## Navigation et lisibilité sur iPhone

La barre d’onglets SwiftUI remplace le sélecteur segmenté de la maquette (p. 7) et garde les trois destinations. La température et les précipitations sont visibles avant les champs de saisie. Le journal du jour est l’action principale de l’aperçu. La localisation conserve ses coordonnées enregistrées et affiche un libellé issu du géocodage inverse quand il est disponible. Le repère reste visible sur la carte sans adresse résolue. Le PDF représente le tracé conservé en encre noire pour assurer sa lisibilité sur papier.
