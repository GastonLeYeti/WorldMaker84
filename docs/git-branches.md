# Git et branches en parallèle

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Convention de branches

**[TRANCHÉ]** Une branche par **tâche précise**, pas par lot entier — granularité fine. Un lot (voir découpage en lots, à venir) se traduit donc en plusieurs branches successives ou parallèles, chacune correspondant à une tâche délimitée, plutôt qu'une seule branche longue vivant pendant toute la durée du lot.

## Isolation par worktree

**[TRANCHÉ]** Chaque tâche menée en parallèle sur une branche différente l'est dans son propre **git worktree** — voir [`environnement-dev.md`](environnement-dev.md) pour le détail de l'isolation de base de données que ça implique côté `bin/dev`. Ce choix remplace l'isolation par conteneur Docker envisagée initialement : Docker reste prévu, mais uniquement pour le déploiement en production en fin de V1.0.0.

## Fusion vers `main`

**[TRANCHÉ]** Une PR est fusionnée dans `main` **avant** la recette de la cliente, qui teste sur `main` :

- **Toutes les PR** : la PR est fusionnée (squash merge) quand la revue de code et la revue de sécurité sont
  validées et que la CI est verte sur la branche rebasée sur `main` à jour, puis la branche distante est supprimée.
  Le ticket passe alors en recette.
- **Cœur du modèle de données** (PR portant le label `core-model` : `User`, `Party`, `PartyMembership`, migrations,
  `db/schema.rb`, policies, projections — voir [`architecture.md`](architecture.md)) : même fusion,
  sous le verrou de concurrence ci-dessous. Ces entités sont les fondations dont dépend tout le reste de
  l'application (scoping de sécurité, rattachement des parties, rôles MJ/joueur) : la revue de code et la revue de
  sécurité y sont d'autant plus strictes.

Personne ne pousse directement sur `main`. Une branche fusionnée n'est jamais réutilisée : un ticket renvoyé
après fusion repart d'une nouvelle branche créée depuis `main`.

## Branche de documentation `docs/documentation`

**[TRANCHÉ]** La documentation liée à un ticket reste dans la PR de ce ticket. La branche permanente
`docs/documentation` porte la documentation qui ne relève d'aucune PR de code : le README, et la documentation
technique transverse ou spécifique (guides, procédures, schémas d'architecture).

- **Départ** : le travail part d'un ticket ou d'une demande de la cliente. Le travail se fait dans un worktree sur
  `docs/documentation` et commence par `git merge origin/main` pour repartir de la documentation à jour — jamais de
  rebase ni de `--force`, la branche étant partagée.
- **Une seule personne à la fois** travaille sur cette branche ; avant de commencer, elle vérifie qu'aucune PR ouverte ne
  part de `docs/documentation`.
- **Fusion** : PR `docs/documentation` → `main`, avec le circuit habituel (revue de code puis revue de sécurité),
  fusionnée en squash **sans supprimer la branche**.
- **Réutilisation** : par exception à la règle « une branche fusionnée n'est jamais réutilisée », cette branche est
  réutilisée après chaque fusion ; le `git merge origin/main` de départ la réaligne sur `main`.

## Concurrence sur le cœur du modèle

**[OBLIGATOIRE]** Une seule branche à la fois (et donc un seul worktree) peut toucher le cœur du modèle de données. Le label `core-model` matérialise ce verrou : avant de commencer, on vérifie `gh pr list --label core-model --state open`. Avant de commencer une tâche sur `User`, `Party` ou `PartyMembership`, il faut vérifier qu'aucune autre branche ouverte ne modifie déjà ces mêmes fichiers, et éviter d'en démarrer une nouvelle dans ce cas — pour éviter les conflits silencieux sur les fondations partagées par tout le reste de l'application.

En dehors du cœur du modèle, plusieurs tâches peuvent avancer en parallèle sur des domaines distincts (carte, combat, référentiel d'univers...) sans restriction particulière, les conflits éventuels étant gérés au niveau du merge.
