# Armes et inventaire

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Ce domaine couvre deux notions liées mais distinctes : l'**arsenal** (`Armory`), qui est un référentiel de contenu propre à chaque `Universe`, et l'**inventaire** d'une fiche de personnage, qui est propre à chaque joueur.

> Les restrictions d'usage par race et par métier, posées dans [`fiche-personnage.md`](fiche-personnage.md) et
> maquettées dans l'onglet Armes, sont intégrées ci-dessous. Ce document est rédigé à partir des maquettes et des
> décisions du client.

## Arsenal de l'univers (`Armory`)

- L'arsenal fait partie du référentiel de contenu propre à chaque `Universe`, au même titre que les races et les métiers (voir [`univers-et-referentiels.md`](univers-et-referentiels.md)) — éditable par le MJ, indépendant d'un univers à l'autre, copié à la création de l'univers. Les compétences, elles, ne font pas partie du contenu par univers : elles forment un pool global.
- **[TRANCHÉ]** À la création d'une partie, le peuplement tire dans l'arsenal un nombre **X** d'objets propre à cette section, réglé par le MJ au Calibrage (de 0 à « tout », 50 par défaut), par un tirage **pondéré par la rareté**, puis **copie** les objets tirés dans la partie : le MJ peut modifier ces copies sans toucher à l'univers, et elles sont **visibles du MJ seul** (les joueurs y accèdent par l'inventaire et le combat). Une partie à univers vierge ne reçoit aucun objet tiré. Détail : [`parties-et-generation.md`](parties-et-generation.md), « Taille de partie et peuplement ».
- Un arsenal peut être composé d'armes piochées dans plusieurs univers officiels (multivers, voir [`univers-et-referentiels.md`](univers-et-referentiels.md)). Chaque arme garde la trace de son univers d'origine.

### Attributs d'une arme

**[TRANCHÉ]** Une entrée d'arsenal porte, en plus de ses restrictions, des attributs d'arme facultatifs : ce jeu est un point de départ, pas une règle de combat.

- **Genre** (`kind`) : `melee` (corps à corps), `ranged` (tir), `thrown` (lancer), `explosive` (explosif), `power` (pouvoir). Clés anglaises en base, libellés français dans `config/locales/fr.yml`.
- **Type de portée** lié au genre : le corps à corps n'a aucun type de portée ; l'explosif est toujours de zone ; le tir et le lancer sont ciblés ou de zone ; le pouvoir est libre (ciblé, de zone ou aucun). Un objet sans genre garde un type de portée obligatoire.
- **Forme et taille d'une arme de zone** (`area_shape`, `area_size`) : obligatoires pour une arme de zone, absentes de tout autre objet. Case (0), croix (1 à 3), cercle (1 à 3), ligne (3, 5 ou 7) ou cône (2, 3 ou 4) ; une arme de zone dont la forme n'est pas précisée dans les données officielles est un **cercle de rayon 1**. La copie d'un univers les conserve. Effet en jeu : [`combat.md`](combat.md), « Formes de zone ».
- **Dégâts** : `NdM` ou `NdM+B` avec B ≥ 0 (« 1d8 », « 2d6+1 ») ; un bonus négatif (« 1d8-1 ») est refusé.
- **Portée** : entier ≥ 1, en cases. **[TRANCHÉ]** Pour une arme à distance, elle sert au déclenchement du combat : une cible est à portée si sa distance sur la grille (diagonales comptées pour une case) est inférieure ou égale à cette portée et si sa case est visible des joueurs. Elle borne aussi la visée pendant un combat ; une arme sans portée atteint 1 case (voir [`combat.md`](combat.md)).
- **Rareté** : échelle commune à tous les référentiels, décrite dans [`univers-et-referentiels.md`](univers-et-referentiels.md), « Échelle de rareté ».
- Genre, dégâts, portée et rareté sont **facultatifs** ; le serveur valide la cohérence et la base la garantit par des contraintes.

## Valeur d'armure et bonus de vision

**[TRANCHÉ]** Chaque objet de l'arsenal a une **catégorie**, **arme** ou **armure** (obligatoire ; les objets créés
avant son introduction sont des armes), et porte deux valeurs de jeu, réglées par le MJ :

- une **valeur d'armure**, entier ≥ 0, **toujours 0 pour une arme** (le serveur le valide, la base le garantit). La **défense** d'un personnage vaut 10 + modificateur de Dextérité +
  **somme des valeurs d'armure de tous les objets équipés** : les armures équipées se cumulent (voir
  [`fiche-personnage.md`](fiche-personnage.md), « Points de vie et défense ») ;
- un **bonus de vision**, en cases, **positif ou négatif** (un malus est permis, par exemple un heaume qui réduit le
  champ de vision). Les bonus de vision de **tous les objets équipés s'additionnent** au rayon de vision du
  personnage, qui ne descend jamais sous 1 case (voir
  [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md), « Rayon de vision »).

Un objet seulement présent dans le sac, non équipé, ne compte ni pour la défense ni pour la vision.

## Restrictions d'usage par race et par métier

**[TRANCHÉ]** Chaque objet de l'arsenal porte **deux restrictions indépendantes** :

- **Races autorisées** — soit « toutes les races », soit une liste de races de l'`Universe`.
- **Métiers autorisés** — soit « tous les métiers », soit une liste de métiers de l'`Universe`.

**[TRANCHÉ]** La règle d'accès est un **OU** : un personnage peut équiper l'objet dès que **sa race figure dans les races autorisées, ou que son métier figure dans les métiers autorisés**. Exemple donné par le client : une hache à deux mains réservée aux Orcs et aux métiers guerriers reste utilisable par un Orc quel que soit son métier, et par un Humain guerrier ; elle ne l'est pas par un Humain magicien.

**Conséquence à ne pas manquer** : « toutes les races » / « tous les métiers » signifie **absence de contrainte de ce côté**, et **n'ouvre pas l'objet à elle seule**. Sans cette précision, un objet réservé à quatre métiers mais ouvert à toutes les races deviendrait équipable par tout le monde, la condition « race » étant toujours vraie. Autrement dit :

| Races autorisées | Métiers autorisés | Qui peut équiper |
|---|---|---|
| toutes | tous | tout le monde — l'objet est libre |
| toutes | liste | seulement les métiers de la liste |
| liste | tous | seulement les races de la liste |
| liste | liste | les races de la liste **ou** les métiers de la liste |

**[OBLIGATOIRE]** La restriction est contrôlée côté serveur à l'équipement : une requête d'équipement forgée pour un objet non autorisé est refusée, comme toute autre règle métier (voir [`securite.md`](securite.md)).

Ce que la maquette montre (voir [`parcours-et-ecrans.md`](parcours-et-ecrans.md), onglet Armes) :

- dans la liste, un badge compact par objet (« Libre », « Rôdeur », « Elfe, Demi-elfe », « 4 métiers », « Races · Métiers »), dont le nom accessible donne la règle complète : « Équipable par un personnage appartenant aux races Elfe, Demi-elfe, ou aux métiers Rôdeur. » ;
- à l'édition, un interrupteur « Toutes les races » / « Tous les métiers » et une liste cochable par groupe, une phrase de synthèse en direct, et un rappel que « toutes / tous » n'ouvre pas l'objet à soi seul ;
- la liste des porteurs actuels, chacun marqué conforme ou hors restriction.

**[TRANCHÉ]** Resserrer la restriction d'un objet **déjà porté** par un personnage qui ne la remplit plus est **seulement signalé** : l'objet n'est ni déséquipé ni retiré automatiquement, le MJ décide.

**[TRANCHÉ]** Arme importée d'un autre univers (multivers) : sa restriction cite des races et des métiers de son
univers d'origine, qui ne sont pas forcément retenus dans l'univers composé.

- Les races et métiers **non retenus** dans l'univers composé sont **retirés de la restriction** de l'arme importée ;
  elle ne garde que ceux présents dans l'univers composé.
- Un côté de la restriction qui était une **liste** reste une liste, même vidée par ce retrait : il ne devient jamais
  « toutes les races » / « tous les métiers » (« toutes / tous » signifie absence de contrainte et n'ouvre pas l'objet à
  lui seul, règle OU ci-dessus).
- Si, après ce retrait, **aucune** race ni **aucun** métier retenus ne peut équiper l'arme, elle est **inéquipable**
  dans cet univers : elle **n'est pas importée** et n'en fait jamais partie (ni arsenal de l'univers, ni tirage du
  peuplement d'une partie).
- Une arme libre (« toutes les races » et « tous les métiers ») n'est jamais concernée.

## Inventaire de la fiche personnage

**[OBLIGATOIRE]** L'inventaire d'un personnage joueur doit permettre **plusieurs objets équipables et déséquipables simultanément** — évolution structurante par rapport à une version antérieure où un objet n'était associé qu'à un PNJ, jamais à un joueur, et limité à un seul objet.

- Un `InventoryItem` appartient à un `Character` (`belongs_to :character` — voir [`architecture.md`](architecture.md)).
- Tant que l'inventaire n'existe pas dans l'application, le combat propose à un joueur les armes de l'univers de la partie que sa race ou son métier peuvent équiper (voir [`combat.md`](combat.md), « Choix de l'arme, portée et cibles »).
- Un objet d'inventaire peut être équipé ou déséquipé, dans la limite de la règle d'accès ci-dessus. **[TRANCHÉ]** Il n'y a ni progression par niveaux, ni poids, ni emplacements fixes en V1 : un objet est équipé ou non ; les niveaux sont **[DIFFÉRÉ]** en V2.
- Les objets disponibles pour un personnage proviennent de l'arsenal de l'`Universe` de la partie, mais rien n'empêche le MJ de créer manuellement un objet unique non issu du référentiel (modalité à préciser avec le prestataire si besoin).

> **Précision de maquette** : les maquettes affichent quatre emplacements d'équipement (main directrice,
> main secondaire, armure, talisman) et un bonus d'objet dans la popup Dés. Ce sont des **illustrations**, pas des
> règles : il n'y a pas d'emplacements fixes (un objet est équipé ou non), et aucun bonus d'objet aux jets de dés n'est
> spécifié. Seules la valeur d'armure et le bonus de vision, décrits plus haut, sont des règles. Il n'y a pas de poids
> des objets en V1.

## Type de portée (armes et sorts à distance)

**[OBLIGATOIRE]** Chaque arme ou sort à distance porte un attribut de **type de portée**, utilisé par le moteur de combat (voir [`combat.md`](combat.md)) :

- **Ciblée** : l'action nécessite que la cible soit dans le champ de vision actuel de l'attaquant (ex. arc, pistolet).
- **Zone** : l'action peut viser une case précise dans la portée maximale de l'arme/sort, sans exiger de visibilité directe sur une cible (ex. sort à dégâts de zone).

Ce n'est donc pas une règle de combat globale, mais un attribut propre à chaque entrée de l'arsenal (`Armory`) ou du référentiel de sorts, si un tel référentiel est introduit ultérieurement.
