# Jour civil et fuseau du chantier

**Décision du 6 décembre 2026.** L’auteur choisit Toronto par défaut et un fuseau modifiable par chantier. Il souhaite que le fuseau courant de l’appareil puisse servir de raccourci s’il donne un comportement stable.

Le projet conserve un identifiant IANA explicite. Le raccourci de l’appareil copie cet identifiant une fois. La journée en cours est calculée dans le fuseau du chantier. Une date déjà enregistrée conserve son libellé civil `YYYY-MM-DD`. L’identifiant du chantier et ce libellé forment la clé d’unicité du journal.

Un réglage qui suivrait l’appareil automatiquement pourrait changer la journée en cours pendant un déplacement. Un fuseau unique pour tous les chantiers aurait une implémentation plus courte, mais ne couvrirait pas le réglage demandé.

Les tests doivent couvrir minuit de part et d’autre de Toronto, un changement d’heure et une modification du fuseau d’un projet avec historique.
