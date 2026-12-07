# Fuseau horaire et jour civil

**6 décembre 2026.** J’ai demandé à Codex de lire la conception soumise et de proposer des contrats SwiftData que je peux expliquer à l’oral. Pour le jour civil, il a proposé un fuseau Toronto fixe ou un fuseau enregistré par chantier, avec leurs effets sur les règles du journal et des échéances.

J’ai choisi Toronto par défaut, avec la possibilité de changer le fuseau. J’ai aussi demandé d’utiliser le fuseau de l’appareil si le comportement reste stable. Codex a traduit cette demande en une copie explicite du fuseau courant. La date civile sauvegardée reste stable après un changement de réglage. La décision est documentée dans [Jour civil et fuseau du chantier](../decisions/001-jour-civil.md).
