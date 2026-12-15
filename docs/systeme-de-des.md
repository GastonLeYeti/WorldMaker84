# Système de dés

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Modes de saisie

Deux modes de saisie coexistent dans le **même historique** de partie :

- **Lancer virtuel** : sélection des dés (d4, d6, d8, d10, d12, d20) et de leur nombre, résultat généré par le serveur, avec une **animation de lancer en 3D** dans une popup (voir « Rendu 3D »), affichant la somme de façon dynamique au fur et à mesure.
- **Saisie manuelle d'un lancer physique** : le résultat d'un lancer de dés réels est simplement inscrit par l'utilisateur, sans animation, mais enregistré au même titre qu'un lancer virtuel dans l'historique.

**[TRANCHÉ]** Un lancer compte **10 dés au maximum**, en lancer virtuel comme en saisie d'un lancer physique. C'est une règle de jeu, pas une simple limite technique : le serveur refuse un lancer de plus de 10 dés, même par requête forgée.

**[TRANCHÉ]** Un compte fait au plus **20 lancers par minute**, lancers virtuels et saisies physiques confondus. Au-delà, le serveur répond 429 avec un message en français, sans tirage ni écriture.

**[TRANCHÉ]** **Lancer mixte** : un lancer combine plusieurs types de dés (par exemple 1d20 + 2d6), dans la limite de 10 dés au total.

**[TRANCHÉ]** **Lancer mixte** : un lancer combine plusieurs types de dés (d4, d6, d8, d10, d12, d20), par exemple 1d20 + 2d6, dans la limite de 10.

**[TRANCHÉ]** **Avantage et désavantage par type** : le joueur désigne un type de dé du lancer ; **un** dé de ce type est lancé deux fois, on garde le meilleur résultat (avantage) ou le pire (désavantage). Les autres dés ne changent pas. Le second jet compte dans le plafond de 10 dés ; le serveur tire tout.

**[TRANCHÉ]** **Critiques et verdict** : sur un d20, un 20 naturel est une réussite critique et un 1 naturel un échec critique (lu sur le d20 conservé en cas d'avantage ou de désavantage). Le verdict « Touché » (total ≥ Défense) ou « Raté » n'est affiché qu'au MJ, ou au joueur si la Défense lui est visible ; la TV affiche le total, jamais la Défense.

**[TRANCHÉ]** **Rendu 3D** : la valeur vient du serveur, le client n'anime que jusqu'à elle (la face du haut porte la valeur imposée) et l'affiche au-dessus du dé. La physique est simulée hors de l'interface, dans un Web Worker, et rejouée depuis une graine. Sans WebGL, les valeurs s'affichent en 2D ; sous `prefers-reduced-motion`, le résultat s'affiche directement.

**[TRANCHÉ]** **Apparence des dés** : réglée dans le Profil, vue par tous les joueurs de la partie ; une couleur parmi 8 teintes nommées (tokens `--dice-*`) et une finition parmi mat, verre, métal et nacré. Par défaut : la teinte accent, finition mat.

**[TRANCHÉ]** **Son des dés** : coupé par défaut ; c'est une préférence locale du navigateur, pas une donnée du compte.

Voir le déroulé séquencé dans [`flux-temps-reel.md`](flux-temps-reel.md), flux 3.

## Moteur de résolution

Le moteur applique le mécanisme **d20 + modificateur de caractéristique**, avec gestion de l'**avantage et du désavantage** — au lieu d'un empilement de bonus/malus numériques ponctuels —, ainsi que des bonus et malus liés à l'état du personnage ou à la situation.

**[TRANCHÉ]** **Avantage et désavantage sur le type de dé choisi.** Le joueur désigne un type de dé du lancer (d4, d6, d8, d10, d12 ou d20). **Un** dé de ce type est lancé deux fois : on garde le meilleur résultat en cas d'avantage, le pire en cas de désavantage. Les autres dés du lancer ne changent pas. Le second jet compte dans le plafond de 10 dés ; le serveur tire tous les dés.

**[TRANCHÉ]** **Critiques.** Sur un d20, un 20 naturel est une **réussite critique** et un 1 naturel est un **échec critique** : le serveur le calcule et le résultat l'affiche en toutes lettres. Avec avantage ou désavantage, le critique se lit sur le d20 conservé.

**[TRANCHÉ]** **Verdict d'attaque.** Si le total est supérieur ou égal à la Défense de la cible, c'est « Touché », sinon « Raté ». Le verdict n'est affiché qu'au MJ, ou au joueur si la Défense lui est visible. La TV affiche le total, jamais la Défense.

Ce mécanisme est décrit plus en détail dans [`univers-et-referentiels.md`](univers-et-referentiels.md), dont il constitue le cœur : il est identique pour tous les univers, quel que soit leur contenu.

## Rendu 3D

**[TRANCHÉ]** Les dés sont animés en 3D (three.js et cannon-es) dans une popup. La valeur vient du serveur : le client ne fait qu'animer le dé jusqu'à cette valeur, qui s'affiche au-dessus du dé. Sous `prefers-reduced-motion`, le résultat s'affiche directement, sans animation.

**[TRANCHÉ]** La popup est montée dans le shell de partie, donc présente sur chaque onglet, pour le MJ comme pour les joueurs. Le bouton « Dés » de la barre de partie l'ouvre ; elle charge l'historique de la partie à l'ouverture de la page puis suit les lancers de la partie en temps réel (voir `flux-temps-reel.md`, section 3).

## Apparence des dés par joueur

**[TRANCHÉ]** Chaque joueur règle l'apparence de ses dés dans son Profil (voir [`comptes-utilisateurs.md`](comptes-utilisateurs.md)) ; tous les joueurs de la partie la voient sur ses lancers.

- **Couleur** : une parmi 8 teintes nommées.
- **Finition** : mat, verre, métal ou nacré.
- Par défaut : la teinte accent, en finition mat.
- Stockage : `users.dice_color` (`accent`, `graphite`, `ivory`, `forest`, `midnight`, `blood`, `amber`, `violet`) et `users.dice_finish` (`mat`, `verre`, `metal`, `nacre`), colonnes non nulles avec contrainte `CHECK` et validation du modèle, alignées sur `diceStyle.js`.
- Chaque lancer diffusé ou renvoyé porte `author_dice_style: { color, finish }`, lu sur le compte de l'auteur (liste blanche de `DiceRollProjection`).
