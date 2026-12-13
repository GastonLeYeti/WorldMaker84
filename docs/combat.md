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

## Déplacement

**[TRANCHÉ]** Un personnage se déplace de **6 cases par tour**, une case valant 1,5 m. La valeur s'affiche en cases (« 2 / 6 cases »).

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

## Effet d'une attaque de zone sur le brouillard

**[TRANCHÉ]** Une attaque de zone qui touche une case hors du champ de vision des joueurs (ex. une grenade lancée « à l'aveugle ») **ne révèle pas automatiquement** cette case dans le brouillard. Le résultat de l'impact (précision, dégâts, présence d'un ennemi touché) est calculé côté serveur et connu du MJ, qui n'a jamais de brouillard — mais l'état visuel de la carte pour les joueurs reste inchangé tant qu'aucun personnage n'a effectivement une ligne de vue sur la case.

La narration du résultat (« la grenade a explosé ») se fait **verbalement, hors application** — aucune fonctionnalité de journal d'événements écrit n'est prévue pour ce cas.
