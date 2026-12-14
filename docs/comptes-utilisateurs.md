# Comptes utilisateurs, identification et rôles

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Inscription et identifiant lisible

- Inscription : pseudo, email, mot de passe.
- À l'inscription, génération d'un identifiant lisible unique au format `#XYZ-1234` (2 premières lettres du pseudo + dernière lettre + 4 chiffres aléatoires), garanti unique sur l'ensemble de la plateforme.
- **[OBLIGATOIRE]** L'identifiant lisible est figé définitivement à l'inscription : il ne doit jamais être recalculé si le pseudo change ultérieurement.
- L'identifiant lisible est un champ d'affichage et de recherche, distinct de la clé primaire technique utilisée dans les relations internes du modèle de données.
- **[TRANCHÉ]** Normalisation du pseudo pour le préfixe de l'identifiant : espaces de début et de fin retirés, accents repliés sur la lettre de base (« Éloïse » → `ELOISE`), mise en majuscules, puis seules les lettres A–Z sont conservées ; chiffres, espaces internes, ponctuation, emoji et autres alphabets sont ignorés. Le préfixe est les deux premières lettres retenues suivies de la dernière ; une lettre manquante est remplacée par `X` (« A » → `AXA`, « Al » → `ALL`, « 42 » ou un pseudo d'emoji → `XXX`). Le pseudo est obligatoire (non vide après suppression des espaces) ; son unicité n'est pas imposée.
- **[TRANCHÉ]** Les quatre chiffres sont tirés au hasard ; en cas de collision avec un identifiant existant, le tirage est repris (50 tentatives au plus). L'unicité est garantie par un index unique en base. L'identifiant n'est jamais lu depuis les paramètres d'une requête et son attribut est en lecture seule après création.

> L'écran d'inscription annonce l'identifiant qui sera généré (par exemple `#GAN-????`
> pour le pseudo « Gaston ») et indique qu'il est définitif : c'est ce que les autres MJ saisiront pour inviter.

## Profil

- **[TRANCHÉ]** La page Profil est servie à l'adresse singulière `/profil`, sans identifiant de compte dans le chemin : elle concerne toujours le compte connecté, jamais un compte désigné par la requête. Les paramètres acceptés sont en liste blanche (pseudo, thème, apparence des dés, e-mail, mot de passe et sa confirmation, mot de passe actuel) ; `id`, `user_id` et l'identifiant lisible sont ignorés.
- Elle affiche le pseudo et l'identifiant lisible, et permet de modifier le pseudo (non vide après suppression des espaces) sans toucher à l'identifiant lisible, figé.
- Changer l'adresse e-mail ou le mot de passe exige le mot de passe actuel ; sans lui, ou s'il est erroné, la modification est refusée et les anciennes valeurs restent en vigueur. Un changement de mot de passe garde la session courante ouverte.
- **[TRANCHÉ]** **Préférences du compte : thème.** Le compte porte un thème d'interface `system` (par défaut, suit `prefers-color-scheme` de l'appareil), `light` ou `dark`, stocké sur `users.theme_preference` (colonne non nulle, contrainte `CHECK` sur ces trois valeurs, validation du modèle). Il se règle depuis le Profil, par un groupe segmenté Système / Clair / Sombre qui envoie un `PATCH /profil` (CSRF, paramètre en liste blanche, compte courant uniquement, sans mot de passe actuel) ; une valeur inconnue est refusée et l'ancienne reste en vigueur. Le choix est strictement personnel : il n'apparaît dans aucune projection montrée aux autres membres.
- **[TRANCHÉ]** **Préférences du compte : apparence des dés.** Le Profil propose une teinte (8 choix) et une finition (mat, verre, métal, nacré), par boutons radio étiquetés et un aperçu en tokens `--dice-*`, qui envoient un `PATCH /profil` (CSRF, liste blanche, compte courant, sans mot de passe actuel). Une valeur inconnue est refusée (422) et l'ancienne reste. Contrairement au thème, ce choix est vu par les joueurs de la partie sur les lancers de son auteur (voir [`systeme-de-des.md`](systeme-de-des.md)).
- Le layout applicatif des pages connectées pose `data-theme="light"` ou `data-theme="dark"` sur `<html>` selon ce choix, et aucun attribut avec `system`. L'écran TV et les pages sans session (connexion, inscription, accueil) ne lisent jamais la préférence et suivent l'appareil.
- **[TRANCHÉ]** **Fuseau horaire** : stocké sur le compte, initialisé à l'inscription depuis le navigateur, modifiable dans le Profil ; les heures de séance s'affichent dans ce fuseau (voir [`planning-et-seances.md`](planning-et-seances.md)).
- **[TRANCHÉ]** **Apparence des dés** : le joueur règle dans son Profil la **couleur** de ses dés (une parmi 8 teintes nommées, tokens `--dice-*` en clair et en sombre) et leur **finition** (mat, verre, métal ou nacré). Par défaut : la teinte accent, en finition mat. Tous les joueurs de la partie voient cette apparence sur ses lancers (voir [`systeme-de-des.md`](systeme-de-des.md)).
- L'autorisation passe par `ProfilePolicy` (compte connecté), vérifiée sur chaque action.

## Connexion et sécurité du compte

- **[TRANCHÉ]** Après la connexion, l'utilisateur arrive toujours sur le **tableau de bord** (« Vous menez » /
  « Vous jouez »), qu'il ait des parties ou non.
- **[TRANCHÉ]** Protection contre la force brute : le compte est **verrouillé pendant 1 heure après 10 mots de
  passe erronés consécutifs**, puis déverrouillé automatiquement ; les tentatives de connexion, d'inscription et
  de mot de passe oublié sont **limitées à 10 par période de 3 minutes et par adresse IP**.
- **[TRANCHÉ]** Pas de confirmation de l'adresse e-mail en V1 : aucun e-mail n'est envoyé avant le lot Planning
  (fournisseur d'envoi non choisi).

## Avatar

**[TRANCHÉ]** L'avatar est **généré automatiquement** à partir du pseudo, par exemple ses initiales, à la manière
des avatars par défaut de Trello ; le rendu exact est libre. Il n'est pas modifiable : aucune image n'est téléversée
en V1, donc aucun stockage de fichiers ni modération, et aucun contrôle ne laisse croire que l'avatar se change
autrement qu'en changeant de pseudo.

## Suppression du compte

- **[TRANCHÉ]** La suppression **anonymise** le compte : l'adresse e-mail et les données personnelles sont
  effacées, le pseudo est remplacé par « Compte supprimé ». Les fiches de personnage de ce compte restent dans les
  parties où il était joueur, avec une mention du type « Ce joueur a supprimé son compte ».
- **[TRANCHÉ]** La suppression est **refusée tant que l'utilisateur mène une partie active**, c'est-à-dire une
  partie dont il est MJ et qui n'est pas **fermée** (voir [`parties-et-generation.md`](parties-et-generation.md)
  § Fermeture d'une partie ; lecture serveur : `Party.active_led_by(user)`). Le motif est affiché avant l'action et l'invite à fermer d'abord la ou les parties
  qu'il mène.
- **[TRANCHÉ]** La suppression demande une **confirmation** : l'utilisateur saisit le mot « supprimer » avant de
  valider ; sans cette saisie exacte, rien n'est supprimé. La vérification est faite **côté serveur**, y compris
  pour une requête forgée, et seule la saisie exacte est acceptée (ni majuscules, ni espaces autour du mot).
- **[TRANCHÉ]** Le compte anonymisé ne peut plus se connecter (mot de passe remplacé par un secret aléatoire,
  e-mail remplacé par une adresse technique inutilisable) ; ses réglages de notification et ses liens de réponse de
  séance en attente sont effacés, ses appartenances de joueur et son identifiant lisible sont conservés. La
  suppression ferme la session et invalide « se souvenir de moi ».
- **[TRANCHÉ]** L'identifiant lisible d'un compte supprimé est **réservé définitivement** : il n'est jamais
  réattribué.
- **[TRANCHÉ]** La suppression de compte passe **uniquement** par l'action conforme décrite ci-dessus
  (anonymisation, refus tant qu'une partie active est menée, confirmation), le formulaire du bloc « Supprimer le
  compte » de la page Profil (`DELETE /profil`, compte connecté uniquement) : les routes d'annulation de compte
  fournies par Devise (`DELETE /users`, `GET /users/cancel`) ne sont pas routées, et un test de routage échoue si
  elles réapparaissent.

## Rôles : MJ et Joueur

Le rôle n'est jamais un attribut fixe du compte : il se déduit de la relation avec chaque `Party` (voir [`architecture.md`](architecture.md)). Un même compte peut être Maître du Jeu de ses propres parties et, simultanément, joueur dans les parties d'autres MJ — avec le même compte, en même temps.

Cette dualité doit être visible dans l'interface : le tableau de bord présente deux listes distinctes, « Vous menez » et « Vous jouez », et l'onglet Partie côté joueur rappelle explicitement que le rôle appartient à la table, pas au compte.

## Invitation à une partie

Deux mécanismes coexistent pour qu'un joueur rejoigne une partie (voir le détail séquencé dans [`flux-temps-reel.md`](flux-temps-reel.md), flux 5) :

- Invitation directe via l'identifiant lisible du joueur (le MJ saisit l'identifiant de la personne qu'il souhaite inviter).
- Lien ou code de partie partageable, pour inviter une personne sans connaître son identifiant à l'avance.

> Les deux mécanismes cohabitent sur le même écran « Rejoindre une partie », mais pas
> à égalité : les **invitations reçues** sont présentées en premier, parce que c'est le cas courant ; la saisie
> d'un code vient ensuite. Accepter une invitation mène à la **création de la fiche personnage**, pas directement
> à la table.

## Notifications par e-mail

Chaque compte dispose de réglages de notification indépendants par catégorie, accessibles depuis son profil :

| Catégorie | Déclencheur |
|---|---|
| Notification de séances | Le MJ d'une de mes tables propose, annule ou reporte une séance |
| Rappel de séance | 24 h avant une séance à laquelle je participe |
| Réponse d'un joueur | Un joueur répond à une séance que j'ai proposée |
| Invitation | Un MJ m'invite à rejoindre une partie |
| Relance | Une séance à laquelle je n'ai pas répondu approche (relance automatique 48 h avant) |

- **[OBLIGATOIRE]** Un utilisateur ayant désactivé une catégorie ne reçoit aucun e-mail de cette catégorie, y compris les relances automatiques, qui relèvent de la catégorie « Relance ».
- **[OBLIGATOIRE]** L'adresse e-mail d'un compte reste privée : elle n'est jamais visible par les autres membres d'une partie (voir [`securite.md`](securite.md)).

Le détail des envois, relances et rappels est spécifié dans [`planning-et-seances.md`](planning-et-seances.md).
