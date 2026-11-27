# Créatures

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Les créatures font partie du référentiel de contenu propre à chaque `Universe`, au même titre que les races, métiers et arsenaux (voir [`univers-et-referentiels.md`](univers-et-referentiels.md)) — elles sont éditables par le MJ via l'interface de gestion du référentiel, et indépendantes d'un univers à l'autre.

## Règles fonctionnelles

- **[TRANCHÉ]** Les créatures forment une **section** du peuplement d'une partie à sa création (voir [`parties-et-generation.md`](parties-et-generation.md), « Taille de partie et peuplement ») : la génération tire dans le bestiaire de l'univers un nombre **X** de créatures propre à cette section, réglé par le MJ au Calibrage (de 0 à « tout », 50 par défaut, plafonné au nombre de créatures disponibles), par un tirage **pondéré par la rareté**. Ce nombre est indépendant de la taille de partie, qui fixe le nombre de PNJ.
- **[TRANCHÉ]** Les créatures tirées sont **copiées dans la partie** : le MJ peut modifier ces copies sans toucher à l'univers. Elles sont **visibles du MJ seul** (les joueurs les découvrent en jeu, notamment par le combat) et **ne sont pas placées automatiquement** sur la carte : le MJ les place lui-même. Une partie à univers vierge ne reçoit aucune créature tirée.
- Comme le reste du référentiel d'univers, les créatures doivent être créables, modifiables et supprimables via une interface dédiée, pas uniquement en base de données.
- Une créature du référentiel est rattachée à un `Universe` (`belongs_to :universe`), jamais directement à une `Party` — elle peut être réutilisée dans toutes les parties s'appuyant sur cet univers ; seule sa copie, créée par le peuplement, appartient à une partie.

## Attributs d'une créature

- **[TRANCHÉ]** Nom (obligatoire, unique au sein d'un univers), description (texte libre) et origine facultative (`source_universe`, comme pour l'arsenal).
- **[TRANCHÉ]** Les six caractéristiques fixes (force, dextérité, constitution, intelligence, sagesse, charisme) : entiers de **1 à 30** inclus.
- **[TRANCHÉ]** Points de vie : entier de **1 à 999** inclus.
- **[TRANCHÉ]** Comportement : texte court de **280 caractères au plus**.
- **[TRANCHÉ]** Rareté **obligatoire**, une clé de l'échelle commune décrite dans [`univers-et-referentiels.md`](univers-et-referentiels.md), « Échelle de rareté » ; toute autre valeur, libellé français compris, est refusée.
- Le serveur valide ces règles et la base les garantit par des contraintes. La politique d'autorisation est celle de l'univers : un univers officiel est en lecture seule, un univers propre n'est accessible qu'à son MJ.
- Ce jeu d'attributs n'est pas une règle d'équilibre ; une créature doit pouvoir être engagée dans le système de combat ([`combat.md`](combat.md)) au même titre qu'un PNJ ou un personnage joueur, avec ses propres caractéristiques et points de vie.
