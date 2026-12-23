# Environnement de développement

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Cette section garantit qu'une session de développement démarrée à froid, sur un poste propre ou dans un nouveau worktree, peut relancer l'application et vérifier son travail sans dépendre d'étapes non documentées.

## Lancement standardisé

**[TRANCHÉ]** Le lancement de l'environnement local passe par un **script unique** (`bin/dev`), pas par une suite d'étapes manuelles à mémoriser ou à redécouvrir à chaque session. Ce script doit démarrer, en une seule commande :

- Le serveur Rails.
- Le worker Solid Queue (traitement asynchrone — génération de partie, voir [`parties-et-generation.md`](parties-et-generation.md)).
- Le serveur de développement Vite pour l'île React (carte/canvas, voir [`architecture.md`](architecture.md)).
- Toute autre brique nécessaire au fonctionnement complet de l'application en local (Action Cable est servi par le même process Rails, pas de process séparé à démarrer).

**[OBLIGATOIRE]** Une personne qui exécute `bin/dev` sur un poste propre (dépendances installées, base de données créée) doit obtenir une application pleinement fonctionnelle sans étape manuelle supplémentaire.

## Isolation par worktree

**[TRANCHÉ]** Chaque tâche menée en parallèle utilise son propre **git worktree** (pas Docker) pour s'isoler des autres worktrees actifs sur la même machine. `bin/dev` dérive automatiquement le nom des bases de données à partir du **nom du worktree** courant, au format `wm84_<env>_<worktree>` (ex. `wm84_dev_bin-dev-worktree-isolation`, `wm84_test_bin-dev-worktree-isolation`), ainsi qu'un port propre au worktree, ce qui évite les collisions entre worktrees partageant la même instance PostgreSQL locale sans avoir à orchestrer un conteneur par worktree.

Ce choix remplace l'isolation par conteneur Docker envisagée initialement : les worktrees sont une technique déjà maîtrisée sur ce projet, et évitent le coût d'exploitation d'un `docker-compose` par worktree pour un simple besoin d'isolation de base de données.

**[TRANCHÉ]** Docker n'est pas abandonné pour autant : il est différé à la fin de la V1.0.0, comme outil de **containerisation du déploiement en production**, pas comme outil de confort de développement local. Le prestataire reste libre de la modalité technique exacte de ce déploiement conteneurisé le moment venu.

**[TRANCHÉ]** Le segment `<worktree>` **garde les tirets** du nom du worktree : le worktree `bin-dev-worktree-isolation` donne `wm84_dev_bin-dev-worktree-isolation`. Le nom est mis en minuscules ; lettres, chiffres et tirets sont conservés, toute autre suite de caractères devient un souligné, et les séparateurs en début ou en fin sont retirés. Au-delà de 40 caractères, le segment est raccourci et suffixé d'une empreinte de 6 caractères pour rester unique, afin qu'avec le gabarit par défaut le nom de base reste sous la limite de 63 octets de PostgreSQL (`config/worktree_identity.rb`) ; un `DATABASE_NAME_FORMAT` personnalisé plus long peut dépasser cette limite.

### Scripts du worktree

- `bin/setup` : installe les dépendances Ruby et JavaScript (`npm ci`, avec la version de Node de `.node-version`), puis crée ou met à jour (migrations en attente) les bases de développement (primaire et Solid Queue) et la base de test du worktree, et charge les seeds de développement à chaque exécution (voir [Données de développement](#données-de-développement-seeds)). Il est idempotent : on peut le relancer à tout moment. Il ne supprime jamais de base, y compris des bases portant un autre format de nom encore présentes sur le poste. Il ne démarre pas l'application.
- `bin/doctor` : diagnostique l'environnement du worktree et affiche une ligne `OK` ou `FAIL` par contrôle (version de Ruby, `DATABASE_URL`, PostgreSQL joignable avec le nom réel de la base de développement, port HTTP, variables obligatoires de `.env.example`) ; il sort avec un code non nul dès qu'un contrôle échoue. Le contrôle du port annonce le port que `bin/dev` utilisera : quand `PORT` est vide et que le port par défaut du worktree est occupé, il annonce le port de repli (`OK`) ; il n'échoue que si `bin/dev` ne pourrait pas démarrer, c'est-à-dire si le `PORT` fixé est occupé ou si tous les ports de la plage de repli (le port par défaut et les 19 suivants) le sont, avec un message qui nomme le port en cause.
- `bin/dev` : vérifie `DATABASE_URL` et `PORT`, puis PostgreSQL, affiche l'URL et le nom réel des bases, puis démarre côte à côte Rails (Puma, avec Action Cable et Solid Queue) et le serveur de développement Vite de l'île React, sur son propre port, et les arrête ensemble. Une valeur invalide l'arrête avant tout démarrage, avec un message explicite et un code non nul.

### Lancer les specs lourdes en local

Prérequis du poste (les dossiers de specs `dev_environment`, `infra`, `service_readiness` et `production_hardening` lancent de vrais processus `bin/setup`, `bin/rails`, PostgreSQL) :

- Ruby par rbenv : `~/.rbenv/shims` doit figurer dans le `PATH` (`export PATH="$HOME/.rbenv/shims:$PATH"`), sinon les sous-processus ne trouvent pas le Ruby de `.ruby-version`.
- Node de `.node-version` (22) : avec le Node 16 par défaut, `npm ci` de `bin/setup` échoue. Exemple : `export PATH=~/.nvm/versions/node/v22.23.3/bin:$PATH`.
- Base de test préparée : `RAILS_ENV=test bin/rails db:prepare`, exigé avant le dossier `service_readiness`.
- Dans un worktree, `bin/vite` échoue : construire l'île avec `npx vite build`.

Toujours borner la commande : `timeout 600 bundle exec rspec spec/dev_environment`. Les attentes internes sont bornées : une commande lancée par `DevEnvironment.run` est arrêtée (groupe de processus TERM puis KILL) à son délai, et la lecture de sa sortie est abandonnée 3 s plus tard même si un processus sorti du groupe garde le tube ouvert ; l'exemple échoue alors avec « timed out » et la sortie lue. Deux lancements simultanés du même exemple à nom de base imposé (`database_naming_spec`) se sérialisent par un verrou ; au bout de 600 s, l'exemple échoue en nommant le fichier de verrou au lieu d'attendre indéfiniment. La CI n'est pas concernée : sans processus orphelin ni lancement concurrent, ces bornes ne sont jamais atteintes.

### Variables d'environnement du développement local

Toutes sont listées dans `.env.example` ; aucune n'est obligatoire en développement.

- `WORKTREE_SLUG` : identifiant du worktree utilisé dans le nom des bases et pour dériver le port par défaut. Valeur par défaut (vide) : le nom du dossier du worktree, normalisé comme décrit ci-dessus.
- `DATABASE_NAME_FORMAT` : gabarit du nom des bases de développement et de test, avec les marqueurs `%{env}` (`development`, `test`), `%{short_env}` (`dev`, `test`) et `%{slug}`. Valeur par défaut (vide) : `wm84_%{short_env}_%{slug}`, soit le format `wm84_<env>_<worktree>`. La base Solid Queue de développement reçoit en plus le suffixe `_queue`.
- `PORT` : port HTTP de `bin/dev`, nombre entier entre 1 et 65535 ; toute autre valeur arrête `bin/dev` et fait échouer `bin/doctor`, avec un message nommant `PORT`. Valeur par défaut (vide) : un port dérivé du worktree dans la plage 3100-3999, ou le suivant libre s'il est occupé. Les liens générés dans les e-mails en développement (mot de passe oublié de Devise, par exemple) pointent vers ce même port : `bin/dev` le transmet à Rails par `PORT`, et en dehors de `bin/dev` (console, `bin/rails runner`) il est recalculé à partir du port par défaut du worktree, ou du premier port libre à cet instant : si `bin/dev` tourne déjà sur le port par défaut, la console voit le port de repli, qui diffère de celui de `bin/dev`. Pour des liens fidèles, fixer `PORT`.
- `VITE_RUBY_PORT` : port du serveur Vite, nombre entier entre 1 et 65535 ; toute autre valeur arrête `bin/dev`. Valeur par défaut (vide) : le port HTTP du worktree + 1000, ou le suivant libre s'il est occupé ; `bin/dev` l'affiche au démarrage.
- `DATABASE_URL` : connexion PostgreSQL seule (hôte, port, utilisateur, mot de passe), par exemple `postgres://utilisateur:mot-de-passe@localhost:5432`, **sans nom de base** : en développement et en test, le nom de base est toujours dérivé du worktree. Une URL portant un nom de base (`postgres://localhost/somedb`, ou paramètre `database=`) est refusée par `bin/dev`, `bin/doctor` et toute commande Rails de développement ou de test ; elle n'est jamais utilisée en silence. Une URL mal formée est signalée comme telle, sans jamais afficher sa valeur, qui peut contenir un mot de passe. Valeur par défaut (vide) : socket local avec l'utilisateur du système. La configuration de production n'est pas concernée.

### Île React et Action Cable

La version de Node attendue est celle de `.node-version` (vérifiée par `bin/doctor`). La page de démonstration `/demo/island`, routée en développement et en test uniquement, monte l'île React (composant `react-konva` de test) et s'abonne au canal de démonstration en réception seule ; la connexion Action Cable exige une session Devise. Hotwire (Turbo, Stimulus) reste chargé par importmap : l'île est un bundle Vite distinct, inclus uniquement par les pages qui en ont besoin. En développement, l'adaptateur Action Cable est `async` (un seul processus) : un message se diffuse depuis la console web de Rails, pas depuis `bin/rails console`.

## Vitrine publique

La vitrine est un site statique (une page, sans panneau de connexion) publié avec GitHub Pages. Elle présente le produit
au présent, appelle à « Suivre le projet » (dépôt GitHub) et reprend le titre, les teintes et la scène de l'accueil de
l'application.

- **Sources** : `site/` (page, feuille de style propre à la vitrine, comportement, images, configuration du bundle de dés). Les textes de la page sont écrits en français avec la typographie française et l'apostrophe courbe ; ceux de l'application restent dans `config/locales/fr.yml` avec l'apostrophe droite. Le titre de la page est identique à `home.show.headline`.
- **Fichiers partagés avec l'accueil** : tokens, base, composants, scène, `showcase.css`, police Parkinsans, `app/frontend/showcase/fogReveal.js` (la TV du héros) et les images des dés posés (`app/assets/images/showcase/`). Ils ne sont jamais copiés dans `site/` : `bin/site build` les assemble à la construction, une seule source donc aucune divergence.
- **Dés 3D** : le module de dés de l'application (`app/frontend/components/dice/`) est empaqueté sans modification par Vite (`site/dice/vite.config.js`) ; seul le plateau est rendu invisible (`site/dice/three-tray-less.js`). Le bundle ne se charge que lorsque le navigateur est inactif et jamais sous `prefers-reduced-motion` (dés posés en image, état final figé).
- **Commandes** : `bin/site build [dossier]` (par défaut `tmp/site`), `bin/site check [dossier]`, `bin/site preview` (http://127.0.0.1:4000, `SITE_PORT` change le port). `check` refuse toute ressource externe (hors dépôt GitHub), tout `@import`, tout style ou script en ligne, tout fichier référencé absent, une image de plus de 180 ko, un site de plus de 3 Mo, un titre différent de l'accueil et tout terme sur la fabrication du projet.
- **Sécurité de la page** : politique de contenu en `<meta>` (`default-src 'none'` ; styles, scripts, images et polices de la même origine), aucune ressource externe à l'exécution, référent coupé.
- **Publication** : `.github/workflows/pages.yml`, sur `main` seulement (et à la demande), permissions minimales (`contents: read` pour construire ; `pages: write` et `id-token: write` pour déployer), actions épinglées par SHA complet. Le dépôt doit avoir Pages réglé sur la source « GitHub Actions ». `ci.yml` assemble et vérifie le site à chaque PR.
- **Adresse** : l'accueil de l'application renvoie vers la vitrine par `config.x.showcase_url` (variable `SHOWCASE_URL`, `.env.example`).

## Données de développement (seeds)

**[TRANCHÉ]** Un jeu de données de développement est chargé **automatiquement à chaque setup** : un univers de test pré-rempli (compétences, races, métiers, arsenal, quelques créatures), pas une base vide. Objectif : pouvoir immédiatement tester une fonctionnalité (créer une partie, une fiche personnage, lancer un combat) sans devoir d'abord construire un référentiel complet à la main à chaque session.

`bin/setup` charge ces seeds (`db/seeds.rb`, via `bin/rails db:seed`) à **chaque exécution**, y compris quand les bases existent déjà : ils doivent donc être **idempotents** (`find_or_create_by!` ou équivalent), sans jamais dupliquer ni écraser une donnée. Ils sont chargés uniquement dans la base de développement du worktree ; la base de test n'en reçoit jamais (les tests construisent leurs propres données), pas plus que la base d'un autre worktree.

Ce jeu de seeds doit rester distinct des données de production — voir [`securite.md`](securite.md) pour les règles de séparation des environnements et de gestion des identifiants/secrets. Il est également distinct des **univers officiels** (voir [`univers-et-referentiels.md`](univers-et-referentiels.md)), qui sont des données de production destinées aux utilisateurs finaux, pas des seeds de développement.

## Variables d'environnement et secrets

Conformément à [`securite.md`](securite.md), aucune clé ou identifiant (base de données, fournisseur IA, etc.) ne doit être commité. Le prestataire doit fournir, avec le script `bin/dev`, un fichier d'exemple (`.env.example` ou équivalent Rails credentials) listant les variables attendues sans leurs valeurs réelles, pour que chacun sache quoi renseigner sans avoir à deviner ou à explorer le code pour les trouver.

### Variables obligatoires en production

Deux variables n'ont aucune valeur par défaut en production : l'application **refuse de démarrer** si l'une est absente, vide ou ne contient que des espaces, avec un message qui la nomme. En développement et en test, elles restent facultatives (valeurs de repli neutres).

| Variable | Rôle |
|---|---|
| `MAILER_SENDER` | Adresse de service de l'expéditeur des e-mails (Devise), par exemple `"World Maker84 <no-reply@votre-domaine>"`, jamais une adresse personnelle. |
| `MAILER_HOST` | Nom d'hôte public de l'application, sans protocole, utilisé pour construire les liens des e-mails (toujours en `https`). |

En production, HTTPS est forcé (`force_ssl` ; `assume_ssl` reste désactivé, car il ferait traiter toute requête comme HTTPS et supprimerait la redirection : le proxy d'hébergement doit transmettre `X-Forwarded-Proto`) : redirection de HTTP vers HTTPS, en-tête `Strict-Transport-Security` et cookies `Secure` ; la sonde `/up` est exclue de la redirection.

### Prérequis de mise en service contrôlés en CI

Un groupe de specs unique, `spec/service_readiness/`, vérifie que les prérequis de mise en service déjà livrés ne régressent pas. Il tourne dans l'étape RSpec de `bin/ci` et de la CI GitHub (`bundle exec rspec`), sans exclusion, et seul avec `bundle exec rspec spec/service_readiness`. Chaque échec nomme la garantie violée.

| Garantie | Contrôle |
|---|---|
| Mode paranoïaque de Devise (`config.paranoid = true`) : « mot de passe oublié » donne la même réponse pour une adresse connue et inconnue, et n'envoie aucun e-mail pour l'inconnue | réponse identique pour une adresse inconnue |
| `MAILER_SENDER` obligatoire en production (absent, vide ou en espaces : démarrage refusé, jamais de repli `example.com`) | démarrage de la production dans un processus enfant |
| `force_ssl` actif en production, liens des e-mails en `https` sur l'hôte `MAILER_HOST` | inspection de la configuration de production |
| Aucune route vers la suppression de compte par défaut de Devise (`registrations#destroy` et `registrations#cancel`, soit `DELETE /users` et `GET /users/cancel`) | parcours des routes |

Le comportement détaillé de chaque garantie reste spécifié par les specs existantes (`spec/production_hardening/`, `spec/devise_setup/`, `spec/requests/users/`, `spec/routing/`) ; le groupe n'en reprend que l'essentiel.

## Jouer à la maison (réseau local)

**[TRANCHÉ]** Pour une partie autour de la table, l'application tourne sur l'ordinateur du MJ et les téléphones, tablettes et la TV des joueurs s'y connectent par le Wi-Fi de la maison, sans hébergement en ligne. Une commande unique, `bin/play`, la lance dans un mode proche de la production. Le nom suit `bin/dev` : `bin/dev` sert à développer, `bin/play` à jouer.

### Lancement et arrêt

Prérequis : `bin/setup` déjà exécuté une fois (dépendances Ruby et JavaScript), PostgreSQL démarré.

```sh
bin/play
```

La commande :

1. crée et migre au premier lancement les bases `wm84_play`, `wm84_play_cache`, `wm84_play_queue` et `wm84_play_cable`, puis les met à jour aux lancements suivants ; elles sont **conservées** d'une partie à l'autre ;
2. charge les univers officiels et le pool de compétences (idempotent) ;
3. précompile les assets (Vite ne reconstruit que si les sources ont changé) ;
4. démarre Puma en `RAILS_ENV=production`, avec Solid Queue et Action Cable dans le même processus, sur le port **8484** de toutes les interfaces ;
5. affiche les adresses à ouvrir sur les autres appareils : le nom `.local` de l'ordinateur (ex. `http://mon-mac.local:8484`) et son adresse IP privée (ex. `http://192.168.1.49:8484`).

Arrêt : `Ctrl+C` dans le terminal. Les données restent dans les bases `wm84_play*`.

Aucun serveur de développement Vite, aucune console web ni catalogue Lookbook n'est exposé : ce sont des outils du seul environnement de développement.

### Ce qui diffère d'un hébergement

Le mode de jeu local est activé par la variable `WM84_LOCAL_PLAY=1`, positionnée par `bin/play` ; sans elle, la configuration de production destinée à un hébergement reste inchangée.

- **HTTP sans certificat** : `force_ssl` est désactivé, donc ni redirection HTTPS, ni `Strict-Transport-Security`, ni cookie `Secure`. CSRF, Pundit, la Content Security Policy et les autres en-têtes de sécurité restent actifs.
- **Hôtes acceptés** : uniquement le nom `.local` de l'ordinateur et ses adresses IPv4 privées (10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16), calculés au lancement ou fournis par `WM84_PLAY_HOSTS` (liste séparée par des virgules, qui refuse tout autre nom). Les origines Action Cable autorisées sont les mêmes. Toute autre adresse, `localhost` compris, reçoit une erreur 403 : sur l'ordinateur du MJ aussi, on ouvre l'adresse `.local`.
- **Secret** : `secret_key_base` est généré au premier lancement dans `config/local_play.key` (droits 600, ignoré par git) et réutilisé ensuite, ce qui garde les sessions ouvertes d'un lancement à l'autre.
- **E-mails** : aucun serveur d'envoi à la maison, aucun e-mail n'est envoyé (la réinitialisation de mot de passe par e-mail ne fonctionne donc pas dans ce mode).
- Variables facultatives : `WM84_PLAY_PORT` (port, 8484 par défaut), `WM84_PLAY_DATABASE` (nom de base, `wm84_play` par défaut), `WM84_PLAY_HOSTS` (voir plus haut).

Si l'ordinateur change de réseau ou d'adresse IP, relancer `bin/play` : les hôtes acceptés sont recalculés au lancement.

### Préparer la partie

Tant que l'assistant de création de partie n'est pas terminé, la partie de jeu est préparée par une tâche, sur la base du mode de jeu local :

```sh
bin/play prepare MJ=#ABC-1234 UNIVERS_DOSSIER=/chemin/vers/<univers>
```

`bin/play prepare` prépare les bases comme `bin/play`, puis lance `bin/rails play:prepare` avec la configuration du mode de jeu local (le serveur peut tourner en même temps). La tâche peut aussi être appelée directement, avec le `RAILS_ENV` de son choix.

- `MJ` (obligatoire) : identifiant lisible du compte MJ, avec ou sans `#`. Le compte doit déjà exister : la tâche ne crée jamais de compte et ne choisit jamais de mot de passe ; un identifiant inconnu l'arrête avec un message clair.
- `UNIVERS_DOSSIER` (facultatif) : dossier d'un univers officiel au format des seeds (`seeds/<slug>/`), chargé par le chargeur de seeds avant la copie.
- `UNIVERS` (facultatif) : nom de l'univers officiel à copier ; inutile quand un seul univers officiel est chargé.
- `RECREER=1` (facultatif) : crée une nouvelle partie même si la précédente existe.

La tâche crée la partie « Les Cendres de Valmorne », dont le compte indiqué est le MJ, en passant par le domaine de l'application : univers officiel copié pour la partie, pitch publié, génération de la partie, carte générée (forêt, 40 × 30, une ville) puis publiée, code de partie actif et lien TV ouvert (12 h, prolongeable par le MJ). Elle affiche le code de partie et l'adresse du lien TV, jamais d'adresse e-mail. Les joueurs rejoignent avec leur propre compte grâce au code, puis créent leur fiche dans l'application.

Relancée alors que la partie existe (non fermée), la tâche ne crée rien : elle affiche la partie existante et son code actif ; l'adresse du lien TV n'étant pas conservée, le MJ en ouvre un nouveau depuis l'onglet Partie.

### Pare-feu macOS

Au premier lancement, macOS peut demander d'autoriser `ruby` à accepter les connexions entrantes : répondre **Autoriser**. Si le pare-feu est réglé sur « Bloquer toutes les connexions entrantes » (Réglages Système → Réseau → Pare-feu → Options), désactiver ce réglage le temps de la partie, sans quoi les autres appareils n'atteignent pas l'application.

### Veille

L'ordinateur doit rester allumé et ne pas se mettre en veille pendant la partie. Sur macOS, `bin/play` lance Puma sous `caffeinate -i -s`, qui empêche la mise en veille automatique tant que le serveur tourne (le moniteur peut s'éteindre). Fermer le capot d'un portable met tout de même l'ordinateur en veille : le laisser ouvert, ou brancher un écran externe et l'alimentation.
