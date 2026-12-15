# Fiche personnage joueur

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Chaque joueur associé à une `Party` dispose d'une fiche personnage propre (`Character`, voir [`architecture.md`](architecture.md)), comprenant a minima :

- Une **Race** et un **Métier**, choisis librement et indépendamment l'un de l'autre dans le référentiel de l'`Universe` de la partie — voir [`univers-et-referentiels.md`](univers-et-referentiels.md) pour le détail du modèle.
- Les **6 caractéristiques de base**, dérivées de la formule : valeur de base + modificateur(s) de race + modificateur(s) de métier + points librement répartis par le joueur (6 points au total, identiques quel que soit l'univers).
- **Trois compétences** : la compétence raciale (automatique), la compétence de métier (automatique), et une compétence bonus choisie librement dans le pool global des 20 compétences.
- Les **points de vie** et la **valeur de défense** du personnage, calculés par le serveur (voir « Points de vie et défense » ci-dessous).
- Un **inventaire** d'objets équipables et déséquipables, restreint par la race et le métier du personnage — voir [`armes-et-inventaire.md`](armes-et-inventaire.md).

## Exemple concret

Un personnage Orc-Forgeron dans un univers « fantasy médiévale » : la race Orc apporte un bonus de Force et une compétence raciale propre ; le métier Forgeron apporte un bonus de Force supplémentaire, un malus de Dextérité (Force +3, Dextérité −1), et la compétence de métier « peut améliorer une arme grâce à des gemmes ». Le joueur répartit ensuite ses 6 points librement, puis choisit une compétence bonus dans le pool global (par exemple « Perception »). Sa fiche affiche trois compétences au total — raciale, de métier, bonus — ses points de vie, sa défense, et son inventaire (les objets qu'un Orc ou un Forgeron ne peuvent pas équiper n'apparaissent pas comme équipables, voir [`armes-et-inventaire.md`](armes-et-inventaire.md)).

> La structure de la fiche est identique quel que soit l'univers ; seul le contenu des races, métiers et objets change, conformément au principe de séparation moteur/contenu. Le pool de compétences, lui, est désormais le même partout (voir [`univers-et-referentiels.md`](univers-et-referentiels.md)).

## Création

La fiche est créée dans le cadre du référentiel de l'`Universe` de la partie rejointe — voir le déroulé dans [`flux-temps-reel.md`](flux-temps-reel.md), flux 5. Parcours attendu (le **nom du personnage** est saisi à la dernière étape, juste avant « Créer ma fiche », dans le formulaire de création ; il voyage dans la requête des étapes précédentes) :

1. Choix de la **Race** (parmi celles de l'`Universe` de la partie) — applique ses modificateurs et sa compétence raciale.
2. Choix du **Métier**, indépendamment de la race — applique ses modificateurs et sa compétence de métier.
3. **Répartition libre** de 6 points entre les 6 caractéristiques de base — tous les 6 doivent être répartis.
4. Choix d'une **compétence bonus** dans le pool global des 20.

## Ce que montrent les maquettes

> Section rédigée pour aligner ce document sur les écrans maquettés
> ([`parcours-et-ecrans.md`](parcours-et-ecrans.md)).

- **Création en un seul écran à quatre étapes**, avec un aperçu de la fiche mis à jour en direct et servant de récapitulatif final. « Créer ma fiche » n'apparaît qu'une fois les 6 points répartis et la compétence bonus choisie.
- **Valeur construite en direct** : chaque caractéristique affiche son total et sa décomposition Base · Race · Métier · Points.
- **Fiche (joueur et vue MJ)** : trois compétences, chacune avec son **origine** (Raciale · Métier · Bonus) ; plus de liste de compétences à cocher, plus de modificateur de compétence affiché tant que l'effet mécanique n'est pas défini.
- **Inventaire** : un objet que la race ou le métier ne permet pas d'équiper reste visible dans le sac, **sans action « Équiper »**, avec son motif (« Non équipable : réservée aux métiers Clerc, Paladin »).
- Toutes les fiches de la maquette sont calculées sur la formule ci-dessus (base 10 + race + métier + 6 points exactement). Les **niveaux** de personnage et le **poids** des objets ont été retirés des écrans : aucun document ne les spécifie.

Règles tranchées :

- **[TRANCHÉ]** La **valeur de base** d'une caractéristique est **10**, pour les six, avant modificateurs de race et de métier et avant répartition. C'est cohérent avec la formule de modificateur `(score − 10) / 2` : une caractéristique sans bonus ni point donne un modificateur de 0.
- **[TRANCHÉ]** Aucun **plafond** par caractéristique n'est appliqué ; un point réparti ne descend pas sous 0. Un score maximum théorique est donc 10 + modificateurs + 6.
- **[TRANCHÉ]** Le **nom du personnage** est obligatoire et fait **30 caractères au plus**, comptés après retrait des espaces de début et de fin (30 accepté, 31 refusé) ; les espaces de bord ne sont pas conservés. Le serveur refuse (422, motif en clair) un nom absent, vide ou trop long. Les fiches antérieures à ce champ ont reçu le pseudo de leur compte, tronqué à 30 caractères. Le nom est le texte du pion sur la carte (MJ et joueurs). Hors périmètre : renommer une fiche, unicité du nom.
- **[TRANCHÉ]** Une fiche n'existe qu'avec ses **6 points entièrement répartis** : aucune fiche n'est enregistrée tant
  qu'il reste un point à dépenser, et le serveur refuse une création forgée qui n'en répartit pas exactement 6.
- **[TRANCHÉ]** **Exclusion du pool par nom** : une compétence du pool dont le nom est identique à celui de la compétence raciale ou de métier du joueur est affichée désactivée, barrée, avec le motif « déjà acquise — raciale » ou « déjà acquise — métier », et ne peut pas être choisie. La comparaison des noms ignore la casse, les espaces de début et de fin, et les accents : « Pérception », « perception » et « Perception  » valent « Perception ». Le serveur applique la même comparaison et refuse une création forgée qui choisit une compétence déjà acquise.
- **[TRANCHÉ]** Une race et un métier qui portent **la même compétence** : elle ne compte qu'une fois, et le joueur choisit une **seconde** compétence bonus dans le pool. La fiche garde ainsi trois compétences distinctes, plus le bonus.
- **[TRANCHÉ]** Modifier les modificateurs d'une race ou d'un métier **déjà utilisés** par des fiches **recalcule** ces fiches côté serveur ; avant d'enregistrer, le MJ est prévenu : « N fiches seront recalculées ».
- **[TRANCHÉ]** Une compétence maîtrisée apporte **+2** à un jet de d20 qui l'invoque (voir [`univers-et-referentiels.md`](univers-et-referentiels.md)).
- **[TRANCHÉ]** Il n'y a ni niveaux, ni poids, ni emplacements fixes en V1 : un objet est équipé ou non. Les niveaux sont **[DIFFÉRÉ]** en V2.

## Points de vie et défense

**[TRANCHÉ]** Les points de vie dépendent du métier et de la Constitution, la défense de la Dextérité et de
l'équipement porté :

- Chaque métier (`Job`) porte un **dé de vie** obligatoire — d6, d8, d10 ou d12, rien d'autre — choisi par le MJ comme ses modificateurs ; la valeur est validée par le modèle et par une contrainte en base.
- **PV = valeur maximale du dé de vie + 2 × modificateur de Constitution** (Rôdeur d8, Constitution 12 → 10 PV ;
  Barbare d12, Constitution 16 → 18 PV). Les PV maximum sont **calculés à la lecture**
  (`Character#max_hit_points`, via `Rules::CharacterSheet.max_hit_points`) : aucun PV n'est stocké sur la fiche et une
  valeur envoyée par le client est ignorée.
- Chaque objet de l'arsenal porte une **valeur d'armure** (0 pour une arme) — voir
  [`armes-et-inventaire.md`](armes-et-inventaire.md).
- **Défense = 10 + modificateur de Dextérité + somme des valeurs d'armure de tous les objets équipés.** Toutes les
  armures équipées se cumulent ; un objet seulement présent dans le sac ne compte pas.

Le moteur reste un d20 avec `(score − 10) / 2`, et **il n'y a pas de progression par niveaux dans le périmètre V1** :
les points de vie d'un personnage restent de l'ordre de quelques unités à une vingtaine et n'augmentent jamais. Les
valeurs de type 27 / 34 ou 52 / 52 des maquettes, héritées d'un jeu à niveaux, ne sont pas des règles : elles sont
recalculées par la formule ci-dessus.
Des personnages qui progressent demanderaient une **mécanique de progression**, spécifiée nulle part et qui
constituerait un lot à part entière, **[DIFFÉRÉ]** en V2.

## États de PV

**[TRANCHÉ]** L'état d'un personnage (Blessé à 50 % des PV maximum ou moins, Critique à 25 % ou moins, À terre à 0) est calculé par le serveur — voir [`combat.md`](combat.md). Il s'affiche sur la fiche et dans l'onglet Fiches du MJ, jamais sur la vue TV.
