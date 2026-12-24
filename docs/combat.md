# Mode de combat

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Un mode de combat structuré est disponible **dès la V1** — considéré comme un élément qui cadre l'ensemble de la conception du jeu plutôt qu'une fonctionnalité additionnelle greffée après coup.

## Règles fonctionnelles

- **Initiative** — **[TRANCHÉ]** : calculée automatiquement par le serveur, elle détermine l'ordre des tours.
  - initiative = **d20 + modificateur de Dextérité** ;
  - à total égal, le participant à la **plus haute Dextérité** passe d'abord ;
  - si l'égalité persiste (même total, même Dextérité), **le MJ choisit l'ordre** de ces participants.
- **Économie d'actions** : trois types distincts par tour, sur le modèle 5e :
  - **Action**
  - **Action bonus**
  - **Réaction**

## Combat sur la grille

**[TRANCHÉ]** Le combat se déroule **sur la grille de la carte** : positions, déplacements et portées ont un impact mécanique direct. Il réutilise le moteur de pions/grille déjà posé pour la carte hors combat (voir [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md)), plutôt qu'un second système de résolution déconnecté.

## Déclenchement du mode combat

Le mode combat est déclenché **à la main du MJ**, pas automatiquement par un calcul continu de portée/détection. Le cas d'usage type :

1. Le groupe (joueurs) se déplace sur la carte et arrive sur une case occupée par un PNJ ou un monstre, ou à portée d'une arme à distance d'un PNJ/monstre présent sur la carte (arc, pistolet, etc.).
2. Le MJ décide de faire entrer la partie en mode combat.
3. Seuls les personnages/PNJ présents sur la case ou à portée au moment du déclenchement participent au combat initial (des renforts peuvent rejoindre en cours de combat selon le scénario du MJ).

**[TRANCHÉ]** **Portée de déclenchement.** Chaque arme à distance a une **portée en cases**. Une cible est « à portée » si sa distance sur la grille est inférieure ou égale à cette portée, **en comptant les diagonales comme une case**, **et** si sa case est visible des joueurs (ligne de vue, hors brouillard de guerre — voir [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md)). Le MJ déclenche toujours le combat à la main.

## Créatures sur la carte

**[TRANCHÉ]** Le MJ place sur une case libre de la carte (dans la grille, hors mur, sans pion ni autre créature) une créature du bestiaire de l'univers de la partie ; il peut la déplacer et la retirer. Chaque instance a ses propres **PV courants**, initialisés aux PV de la créature, sans jamais modifier le bestiaire. Plusieurs instances d'une même créature se distinguent par un numéro (« Loup des brumes 2 »).

Une instance n'est transmise aux joueurs et à la TV que si sa case est **visible** des joueurs, selon la même règle que les pions : une créature hors de vue n'est jamais nommée côté joueur ni TV. Retirer une instance qui combat la retire aussi du combat.

## Déroulement d'un combat

**[TRANCHÉ]**

- Il y a **au plus un combat actif** par partie (garanti aussi en base).
- Le MJ démarre le combat en choisissant les participants : personnages ayant un pion sur la carte et instances de créatures de la carte. Le serveur lance l'initiative de chacun. Il choisit d'ouvrir ou non une [phase de placement](#phase-de-placement).
- Le combat commence au **round 1** avec le premier participant. Le MJ passe au participant suivant ; après le dernier, on revient au premier et le round augmente.
- Au **début du tour** d'un participant, son action, son action bonus, sa réaction et son déplacement sont remis à zéro.
- Le MJ peut ajouter un participant en cours de combat (son initiative est lancée et il est inséré dans l'ordre, sans changer le participant courant ni le round) ou en retirer un (si c'était son tour, le tour passe au suivant).
- Le MJ termine le combat.
- Le MJ coche ou décoche l'action, l'action bonus et la réaction de tous les participants ; un joueur, celles de son personnage uniquement.

## Phase de placement

**[TRANCHÉ]** Le MJ peut ouvrir une phase de placement entre le lancement du combat et le premier tour ; il peut aussi démarrer sans elle.

- Pendant la phase, ce n'est le tour de personne : ni tour suivant, ni action cochée, ni visée.
- Chaque joueur qui combat peut changer la place de son pion : à **6 cases au plus de sa case de départ** (chemin réel, et non depuis sa dernière place), sur une case libre, accessible et visible. Aucun déplacement n'est décompté. Un joueur dont le personnage ne combat pas ne bouge pas.
- Le MJ place pions et créatures sans limite. La case qu'il choisit pour un personnage devient la **nouvelle case de départ** de son joueur.
- **[OBLIGATOIRE]** Pendant la phase, un personnage qui combat voit **depuis sa case de départ**, où que son joueur pose le pion : essayer des cases ne découvre rien et n'enrichit pas la mémoire du brouillard. Il voit de nouveau depuis sa case réelle dès que la phase est close, que le combat se termine ou qu'il en est retiré ; le brouillard est alors recalculé et diffusé.
- Le MJ clôt la phase : le round 1 commence avec le premier participant.

## PV courants

**[TRANCHÉ]** Les PV courants d'un personnage valent ses PV maximum tant que le MJ n'y a pas touché. Seul le MJ applique des **dégâts** ou des **soins** (un montant entier positif), en combat ou hors combat, à un personnage ou à une instance de créature : le résultat reste compris entre 0 et le maximum.

Un joueur ne reçoit que ses propres PV, son état, ses actions et son déplacement ; ni les PV ni l'état des autres participants ne lui sont transmis, ni à la TV. La TV et la table reçoivent l'ordre d'initiative (noms, participant courant, round), les créatures n'y figurant que si leur case est visible.

En temps réel, chaque joueur qui combat reçoit ces valeurs sur un flux personnel qui lui est propre (`party:<id>:player:<id du compte>`), à chaque changement : dégâts, soins, actions cochées, nouveau tour. Le flux de la table et celui de la TV ne portent que l'ordre public.

## Déplacement

**[TRANCHÉ]** Un personnage se déplace de **6 cases par tour**, une case valant 1,5 m, la diagonale comptant pour une case. La valeur s'affiche en cases (« 2 / 6 cases ») et le compteur est calculé par le serveur.

Pendant un combat, un joueur ne déplace son pion que pendant le tour de son personnage, dans la limite des cases restantes ; le MJ déplace les pions sans limite. Hors combat, le déplacement n'est pas limité.

Pendant son tour, le joueur voit les **cases accessibles** de son personnage ; le MJ voit celles du participant courant.

- Le coût d'un déplacement est la longueur du **chemin réel** autour des murs et des obstacles, pas la distance à vol d'oiseau.
- On **traverse un allié** sans pouvoir s'arrêter sur sa case ; un **adversaire bloque** le passage. Les personnages forment un camp, les créatures l'autre.
- Le serveur calcule les cases accessibles et valide chaque déplacement avec les mêmes règles.
- **[OBLIGATOIRE]** En combat, tout déplacement impossible d'un joueur (mur, case occupée, trop loin, hors de vue, créature cachée) reçoit **le même refus** : « Ce déplacement n'est pas possible. » Seul le refus hors de son tour est distinct.

## États de PV

**[TRANCHÉ]** L'état d'un personnage se déduit de ses PV et est **calculé par le serveur** :

- **Blessé** : PV à 50 % des PV maximum ou moins ;
- **Critique** : PV à 25 % des PV maximum ou moins ;
- **À terre** : PV à 0.

## Réussite critique et verdict d'attaque

**[TRANCHÉ]** Sur un d20, un **20 naturel** est une **réussite critique** et un **1 naturel** est un **échec critique**. Le serveur le calcule et le résultat l'affiche en toutes lettres. Avec avantage ou désavantage, le critique se lit sur le d20 conservé.

**[TRANCHÉ]** Pour une attaque, si le total est supérieur ou égal à la Défense de la cible, c'est « Touché », sinon « Raté ». Le verdict n'est affiché qu'au MJ, ou au joueur si la Défense lui est visible. La TV affiche le total, jamais la Défense.

## Type de portée par arme/sort

**[TRANCHÉ]** Il n'y a pas de règle unique de portée : chaque arme ou sort porte son propre **type de portée**, à modéliser comme un attribut de l'objet/sort dans le référentiel de l'univers (voir [`armes-et-inventaire.md`](armes-et-inventaire.md)) :

- **Ciblée** : nécessite de voir l'ennemi visé (ex. arc, pistolet) — l'action échoue ou est impossible si la cible n'est pas dans le champ de vision actuel de l'attaquant.
- **Zone** : peut toucher une case précise même sans visibilité directe sur une cible (ex. boule de feu à dégâts de zone) — l'attaquant désigne une case dans sa portée maximale, pas nécessairement une cible visible.

## Choix de l'arme, portée et cibles

**[TRANCHÉ]** Tant qu'il n'y a pas d'inventaire, un joueur choisit parmi les **armes de l'univers de la partie que sa race ou son métier peuvent équiper** (règle OU, voir [`armes-et-inventaire.md`](armes-et-inventaire.md)) ; le serveur répond pour toute autre arme comme pour une arme inconnue. Le MJ peut choisir toutes les armes de l'univers de la partie.

L'arme choisie, le serveur donne :

- les **cases à portée** : distance sur la grille, la diagonale comptant pour une case ; une arme sans portée atteint 1 case ; une ligne ou un cône va jusqu'à sa propre taille ;
- les **cibles possibles** parmi les autres participants : à portée **et** dans le champ de vision de l'attaquant pour une arme ciblée ou de corps à corps ; à portée seulement pour une arme de zone. Une créature n'a pas de rayon de vision : seuls les murs l'arrêtent.

La portée, la forme et la taille sont celles de l'arme, jamais celles de la requête.

## Formes de zone

**[TRANCHÉ]** Chaque arme de zone porte sa forme et sa taille :

| Forme | Clé | Tailles | Origine de l'effet |
|---|---|---|---|
| Case | `cell` | 0 (la case seule) | la case visée |
| Croix | `cross` | branches de 1, 2 ou 3 cases | la case visée |
| Cercle (arrondi dès le rayon 2) | `circle` | rayon de 1, 2 ou 3 cases | la case visée |
| Ligne | `line` | 3, 5 ou 7 cases | l'attaquant, dans l'une des 8 directions |
| Cône | `cone` | 2, 3 ou 4 cases | l'attaquant, dans l'une des 8 directions |

- Un cône droit s'élargit de deux cases à chaque pas ; un cône en diagonale est un bloc carré.
- **Un mur arrête l'effet** : une case n'est touchée que si aucun mur ne la sépare de l'origine de l'effet (même calcul que le champ de vision).
- Les **alliés** et le **lanceur** présents sur les cases sont touchés ; le lanceur d'une ligne ou d'un cône n'est pas sur ses cases.
- Le jet d'attaque et les dégâts restent à la main du MJ.

## Ce que sait le joueur

**[OBLIGATOIRE]** Cases accessibles, portée, cibles et zones sont calculées par le serveur **sur ce que le joueur connaît**, pour que sa réponse soit la même quoi que contienne ce qu'il ne voit pas. Le MJ, lui, est servi sur la carte réelle.

- Cases connues : celles que la table voit, celles du champ de vision de son propre pion et, quand la mémoire du brouillard est active, celles déjà vues.
- Une case inconnue n'est **jamais traversée** par un chemin ; elle compte comme **vide** pour une portée ou une zone.
- Un pion ou une créature n'existe pour lui que sur une case visible de la table : il n'est sinon ni cible, ni touché, ni compté, et sa case est annoncée comme libre.
- Le serveur regarde si une case est connue **avant** de regarder ce qu'elle contient : la durée d'une réponse ne dépend pas d'une case inconnue.
- Un compte lit au plus, par minute, 120 fois les cases accessibles, 120 fois la portée et les cibles, et 600 fois les cases touchées (l'écran redemande à chaque case où le pointeur s'arrête) ; au-delà, la demande est refusée (429).

## Visée montrée au MJ

**[TRANCHÉ]** Pendant son tour, un joueur peut **montrer sa visée au MJ** : une arme et une case, ou une direction pour une ligne ou un cône. Une arme ciblée touche la case visée seule, même vide.

- Le **MJ seul** la reçoit, en direct, calculée sur la carte réelle : arme, cases touchées et tous les pions touchés, créatures cachées comprises. Il applique les dégâts à la main.
- **[OBLIGATOIRE]** Ni les autres joueurs ni la TV ne la reçoivent, et la réponse au joueur ne dit rien de plus que son propre affichage.
- Une arme ciblée posée sur un pion qui n'est pas une cible possible (pas de ligne de vue, ou hors du combat) n'est annoncée ni « à portée » ni « touchée », et ne peut pas être montrée au MJ ; l'écran dit pourquoi.
- L'arme et la visée ne durent que le tour. Chez le MJ, la visée reçue remplace la sienne sur la carte, jusqu'à ce qu'il la ferme, choisisse une arme ou que le tour passe.
- Rien n'est enregistré : ni action cochée, ni déplacement, ni brouillard. Un compte montre 20 visées par minute au plus.

## Effet d'une attaque de zone sur le brouillard

**[TRANCHÉ]** Une attaque de zone qui touche une case hors du champ de vision des joueurs (ex. une grenade lancée « à l'aveugle ») **ne révèle pas automatiquement** cette case dans le brouillard. Le résultat de l'impact (précision, dégâts, présence d'un ennemi touché) est calculé côté serveur et connu du MJ, qui n'a jamais de brouillard — mais l'état visuel de la carte pour les joueurs reste inchangé tant qu'aucun personnage n'a effectivement une ligne de vue sur la case.

La narration du résultat (« la grenade a explosé ») se fait **verbalement, hors application** — aucune fonctionnalité de journal d'événements écrit n'est prévue pour ce cas.
