# Système de dés

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Modes de saisie

Deux modes de saisie coexistent dans le **même historique** de partie :

- **Lancer virtuel** : sélection des dés (d4, d6, d8, d10, d12, d20...) et de leur nombre, résultat généré par le serveur, avec une **animation de lancer en deux dimensions** dans l'esprit visuel de Baldur's Gate 3, affichant la somme de façon dynamique au fur et à mesure.
- **Saisie manuelle d'un lancer physique** : le résultat d'un lancer de dés réels est simplement inscrit par l'utilisateur, sans animation, mais enregistré au même titre qu'un lancer virtuel dans l'historique.

**[TRANCHÉ]** Un lancer compte **10 dés au maximum**, en lancer virtuel comme en saisie d'un lancer physique. C'est une règle de jeu, pas une simple limite technique : le serveur refuse un lancer de plus de 10 dés, même par requête forgée.

Voir le déroulé séquencé dans [`flux-temps-reel.md`](flux-temps-reel.md), flux 3.

## Moteur de résolution

Le moteur applique le mécanisme **d20 + modificateur de caractéristique**, avec gestion de l'**avantage et du désavantage** — au lieu d'un empilement de bonus/malus numériques ponctuels, on lance deux d20 et on conserve le meilleur résultat en cas d'avantage, le pire en cas de désavantage — ainsi que des bonus et malus liés à l'état du personnage ou à la situation.

Ce mécanisme est décrit plus en détail dans [`univers-et-referentiels.md`](univers-et-referentiels.md), dont il constitue le cœur : il est identique pour tous les univers, quel que soit leur contenu.
