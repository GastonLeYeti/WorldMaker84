# WorldMaker84 — Cahier des charges fonctionnel et technique

Plateforme de gestion de campagnes de jeu de rôle en ligne. Ce document est le point d'entrée de la documentation projet ; chaque domaine fonctionnel ou technique est détaillé dans un fichier séparé sous [`docs/`](docs/).

> Le projet s'appelle **WorldMaker84**. Le nom « WM42 » qui subsiste dans certains anciens documents et dans le
> nom du dépôt d'origine est un vestige de la première version ; dépôt de référence : `GastonLeYeti/WorldMaker84`.

> Statut : les décisions listées dans les fichiers `docs/` sont actées côté client. Les points encore ouverts sont explicitement marqués **[À VALIDER]** — voir [`docs/points-ouverts.md`](docs/points-ouverts.md) pour la liste consolidée avant chiffrage. La spécification et la maquette (37 planches, voir [`docs/parcours-et-ecrans.md`](docs/parcours-et-ecrans.md)) sont synchronisées dans les deux sens ; les écarts restants sont listés dans [`docs/points-ouverts.md`](docs/points-ouverts.md).
>
> Les documents `docs/planning-et-seances.md`, `docs/parcours-et-ecrans.md`, `docs/design-system-worldmaker84.md`
> et de larges parties des autres documents ont été rédigés à partir du cahier initial et des échanges
> avec le client.

## Vision produit

WorldMaker84 est un outil complet de création et d'animation de campagnes de jeu de rôle sur table, à distance. Ce n'est pas un outil minimaliste pensé pour lancer une partie improvisée en quelques minutes : l'ambition est de permettre à un Maître du Jeu (MJ) de construire un univers de jeu complet — règles, contenu, carte — puis de l'animer en temps réel avec ses joueurs, y compris lors de sessions jouées autour d'une même table avec un affichage collectif.

Trois principes structurent l'ensemble des choix fonctionnels et techniques :

1. **Séparation moteur / contenu** — un moteur de résolution unique, universel et fixe, et un contenu (races, métiers, objets, créatures) propre à chaque univers et entièrement configurable par le MJ ; les compétences forment un pool commun à tous les univers. Voir [`docs/univers-et-referentiels.md`](docs/univers-et-referentiels.md).
2. **Cloisonnement des données par conception** — chaque utilisateur n'accède qu'à ce qui lui revient contractuellement. Voir [`docs/securite.md`](docs/securite.md).
3. **Synchronisation temps réel** — entre MJ, joueurs et affichage collectif, sur la carte, les déplacements et les lancers de dés. Voir [`docs/flux-temps-reel.md`](docs/flux-temps-reel.md).

## Sommaire de la documentation

### Cadrage général
- [`docs/architecture.md`](docs/architecture.md) — Stack technique, principes d'architecture, modèle de données
- [`docs/decisions-stack-technique.md`](docs/decisions-stack-technique.md) — 21 ADR détaillant la stack et l'hébergement proposés (langage, hébergement, temps réel, sécurité transverse, environnement de développement...). **Statut : proposition en attente de validation**, ne prévaut pas sur un document fonctionnel en cas de contradiction
- [`docs/flux-temps-reel.md`](docs/flux-temps-reel.md) — Séquences d'échanges détaillées (connexion, déplacement, dés, génération, invitation, séances, appairage TV)
- [`docs/securite.md`](docs/securite.md) — Règles de sécurité et de contrôle d'accès, impératives
- [`docs/exigences-non-fonctionnelles.md`](docs/exigences-non-fonctionnelles.md) — Performance, charge, disponibilité

### Domaines fonctionnels
- [`docs/comptes-utilisateurs.md`](docs/comptes-utilisateurs.md) — Inscription, identifiant lisible, rôles MJ/Joueur, invitations, notifications
- [`docs/univers-et-referentiels.md`](docs/univers-et-referentiels.md) — Moteur de règles, races et métiers à modificateurs, pool de compétences, univers vierge, univers officiels, multivers
- [`docs/creatures.md`](docs/creatures.md) — Créatures de l'univers, génération et peuplement
- [`docs/armes-et-inventaire.md`](docs/armes-et-inventaire.md) — Arsenal de l'univers, restrictions par race et par métier, inventaire de la fiche personnage
- [`docs/parties-et-generation.md`](docs/parties-et-generation.md) — Création de partie, Pitch/Bible, génération procédurale asynchrone
- [`docs/fiche-personnage.md`](docs/fiche-personnage.md) — Fiche de personnage joueur : répartition, trois compétences, création en 4 étapes
- [`docs/carte-et-brouillard-de-guerre.md`](docs/carte-et-brouillard-de-guerre.md) — Grille, pions, brouillard de guerre à 3 états
- [`docs/systeme-de-des.md`](docs/systeme-de-des.md) — Lancer de dés virtuel et physique, avantage/désavantage
- [`docs/combat.md`](docs/combat.md) — Mode de combat structuré, initiative, économie d'actions
- [`docs/vue-tv.md`](docs/vue-tv.md) — Affichage collectif en lecture seule, appairage par code
- [`docs/planning-et-seances.md`](docs/planning-et-seances.md) — Séances, présences, notifications par e-mail

### Conception d'interface
- [`docs/parcours-et-ecrans.md`](docs/parcours-et-ecrans.md) — Parcours utilisateur et inventaire des écrans maquettés (37 planches : 33 écrans, 2 composants partagés et 2 planches de documentation)
- [`docs/design-system-worldmaker84.md`](docs/design-system-worldmaker84.md) — Système visuel : tokens, composants, mise en page, arbitrages

### Cadrage du développement
- [`docs/environnement-dev.md`](docs/environnement-dev.md) — Lancement standardisé, isolation par worktree, seeds de développement, gestion des secrets
- [`docs/strategie-tests.md`](docs/strategie-tests.md) — Framework RSpec, périmètre obligatoire de couverture
- [`docs/git-branches.md`](docs/git-branches.md) — Convention de branches et worktrees, règles de fusion, concurrence sur le cœur du modèle
- [`docs/criteres-acceptation.md`](docs/criteres-acceptation.md) — Principe de checklist par lot, en complément des tests

### Périmètre et suivi
- [`docs/hors-perimetre.md`](docs/hors-perimetre.md) — Fonctionnalités explicitement exclues de la V1
- [`docs/points-ouverts.md`](docs/points-ouverts.md) — Décisions encore ouvertes avant chiffrage
- [`docs/glossaire.md`](docs/glossaire.md) — Définition des termes métier
