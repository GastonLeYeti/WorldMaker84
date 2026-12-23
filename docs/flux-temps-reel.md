# Flux d'échanges et synchronisation temps réel

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Cette section décrit, séquence par séquence, les échanges attendus pour les interactions critiques de l'application. Les noms d'événements et de canaux (ex. `move_token`, `PartyChannel`) sont indicatifs et donnés pour lever toute ambiguïté fonctionnelle ; le prestataire peut proposer une convention de nommage différente à condition de respecter les séquences et les règles d'autorisation décrites.

## 1. Connexion à une session de partie

| # | Émetteur → Récepteur | Contenu / effet |
|---|---|---|
| 1 | Client (MJ, Joueur ou écran TV) → Serveur | Après authentification (session HTTP existante pour MJ/Joueur, ou lien secret du mode TV pour un écran sans compte — voir flux 7), le client ouvre un abonnement WebSocket au canal de la `Party` concernée. |
| 2 | Serveur | Vérifie que l'utilisateur est le MJ ou un membre (`PartyMembership`) de cette `Party` avant d'accepter l'abonnement. Un écran TV est authentifié par le lien secret propre à la `Party`, sans association à un compte utilisateur. Toute tentative non autorisée est rejetée à ce niveau, pas seulement au niveau des vues. |
| 3 | Serveur → Client | Émet l'état initial de la session, filtré selon le rôle : vision complète pour le MJ, vue filtrée par le brouillard de guerre pour un joueur, vue cumulée sans fiche personnage pour l'écran TV. |

Canal `PartyChannel` (paramètre `party_id`), en réception seule, sans aucune action : le rôle est lu dans `PartyMembership` ; le MJ écoute `party:<id>:gm`, un joueur accepté `party:<id>:table` uniquement ; toute autre personne (anonyme, non-membre, membre d'une autre partie, invitation en attente, partie inconnue) est rejetée à l'abonnement. L'état initial `{ event: "initial_state", map, tokens, presence }` est transmis au seul abonné via `GmProjection.map_state` (MJ) ou `TableProjection.map_state` (joueur), deux projections à liste blanche (`width`, `height`, `cells` pour le joueur ; plus `start_points` pour le MJ) ; `map` vaut `null` tant que la partie n'a pas de carte, et, pour un joueur, tant que la carte n'est pas publiée (le MJ reçoit sa carte en permanence). Quand la carte est servie, `tokens` liste les pions de la carte (`GmProjection.tokens` : `id`, `x`, `y`, `label` ; `TableProjection.tokens` : les mêmes plus `mine`, vrai pour le pion de la fiche du compte abonné) ; `label` est le nom du personnage de la fiche (`Character#name`, jamais le pseudo du compte), positions brutes sans brouillard, jamais d'e-mail, d'identifiant de compte ni de donnée de fiche. Quand la carte n'est pas servie, l'état est exactement `{ event: "initial_state", map: null, presence }` : aucune clé `tokens`, pas même une liste vide. `TokenPositionPolicy#show?` est refusé à un joueur tant que la carte n'est pas publiée. La publication est une mutation HTTP (`POST /parties/:party_id/map/publish`, MJ seul, CSRF) : elle diffuse une seule fois `{ event: "map_published", map }` (`TableProjection.map_state`) sur `party:<id>:table` ; publier une carte déjà publiée ne diffuse rien. L'édition de la carte (`PATCH /parties/:party_id/map`, MJ seul, CSRF) diffuse `{ event: "map_updated", map }` sur `party:<id>:gm` (`GmProjection.map_state`) et, seulement si la carte est publiée, sur `party:<id>:table` (`TableProjection.map_state`, sans point de départ) ; un lot refusé ne diffuse rien. Le point de départ de la carte n'est visible que du MJ : jamais dans la projection table ni dans l'état initial d'un joueur **[TRANCHÉ]**. Pour le MJ, quand la carte est servie, l'état initial porte aussi `fog_memory` (booléen : mémoire du brouillard active ou non) et `vision` (`GmProjection.vision` : pour chaque personnage de la partie, par id, `id`, `name`, `base`, `skill`, `items`, `adjustment`, `total`) ; ces deux clés n'existent jamais côté joueur ni côté TV. Les deux réglages du MJ sont des mutations HTTP (`PATCH /parties/:party_id/map/fog_memory` et `PATCH /parties/:party_id/characters/:id/vision_adjustment`, MJ seul, CSRF, 404 hors partie, 422 pour une valeur invalide) ; sur une carte publiée, chacune recalcule le brouillard et diffuse un `fog_updated` sur `party:<id>:table` et vers les écrans TV. Mémoire coupée, ces messages (comme tout message de table ou de TV) ne contiennent aucune case « seen » ni aucun type de case hors de la vue actuelle.

### Présence des membres et de l'écran TV **[TRANCHÉ]**

La barre de partie montre qui est dans la partie : un pion plein pour un membre connecté, en pointillés pour un membre hors ligne ; le MJ voit en plus « TV connectée ». La présence se déduit des abonnements ouverts, côté serveur :

- Chaque abonnement accepté à `PartyChannel` (un par onglet) et chaque abonnement d'un écran TV à `TvChannel` enregistre une ligne `ChannelPresence` (`party_id`, `user_id` nul pour un écran, `kind` `party` ou `tv`, `connection_key` unique, `expires_at`), avant l'envoi de l'état initial ; la fermeture de l'abonnement la supprime. Le MJ qui s'abonne au flux MJ de `TvChannel` et un abonnement rejeté n'en créent aucune. La base est partagée par tous les processus serveur ; `PartyPresence` (`app/services`) est le seul point de lecture et d'écriture.
- Une ligne ne compte que tant que `expires_at` est dans le futur. Chaque canal la rafraîchit toutes les `TOUCH_EVERY` (30 s) par un minuteur serveur (`periodically`), jamais par une action du client : les canaux restent en réception seule. Une ligne laissée par un processus arrêté brutalement cesse de compter après `TTL` (90 s) ; `PresenceReaperJob` (toutes les minutes, `config/recurring.yml`) la supprime et diffuse le changement.
- Un membre est en ligne tant qu'au moins une ligne non expirée existe pour (partie, compte), quel que soit le nombre d'onglets ; l'écran TV est connecté tant qu'au moins une ligne `tv` non expirée existe pour la partie.
- Chaque changement d'état d'un membre ou de l'écran diffuse un message sur les deux flux de la partie : `{ event: "presence_changed", members: [...] }` sur `party:<id>:table`, et le même avec `tv_connected` (booléen) sur `party:<id>:gm`. Un `member` est `{ pseudo, role, online, dice_style: { color, finish } }` (liste blanche) : le MJ d'abord, puis les joueurs par ordre d'arrivée, jamais une invitation en attente, jamais d'e-mail ni d'identifiant de compte ; `tv_connected` n'atteint jamais le flux table. Un onglet de plus ou de moins pour un membre déjà en ligne ne diffuse rien.
- L'état initial de `PartyChannel` porte la même donnée sous la clé `presence` (même forme sans `event`), selon l'audience de l'abonné. Le style de dés des joueurs (`dice_style`) alimente la clé des dés de la fenêtre de dés.

## 2. Déplacement d'un pion et recalcul du brouillard de guerre

| # | Émetteur → Récepteur | Contenu / effet |
|---|---|---|
| 1 | Client → Serveur | Émet un événement de déplacement contenant l'identifiant du pion et la case cible. |
| 2 | Serveur | Valide la demande : le pion appartient-il à cette `Party` ? L'utilisateur a-t-il le droit de le déplacer (le MJ peut déplacer tout pion, un joueur uniquement le sien) ? La case cible est-elle atteignable (distance de déplacement restante, absence d'obstacle bloquant) ? |
| 3 | Serveur | Si validé : met à jour la position en base, recalcule le champ de vision depuis la nouvelle position (algorithme de type *shadowcasting* sur la grille, tenant compte des murs/obstacles et du rayon de vision du personnage : base 4 cases, +2 avec une compétence « Vision », + bonus ou malus de vision des objets équipés, jamais sous 1 case, plus l'ajustement manuel du MJ — voir [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md)), et met à jour l'état partagé des cases déjà explorées de la `Party`. |
| 4 | Serveur → Clients | Diffuse un état différent par destinataire : position brute pour le MJ, vue filtrée par le brouillard recalculé pour chaque joueur, vue cumulée pour l'écran TV. Rejette et notifie l'émetteur si la demande n'est pas valide, sans modifier l'état partagé. |

Réalisation : la demande est la mutation HTTP `PATCH /parties/:party_id/token_positions/:id` (corps `{x, y}`) ; la case refusée (hors grille, mur, autre pion) renvoie un 422 `{errors}` ; un joueur dont la carte n'est pas publiée reçoit un 404. Le succès diffuse `{ event: "token_moved", token_id, x, y }` sur `party:<id>:gm` ; avant la publication (déplacement du MJ), seul le flux MJ reçoit le message.

Pour un joueur, la demande vers une case de la grille qui n'est pas actuellement visible reçoit un 422 `{errors}` unique, au message identique quel que soit le contenu de la case (mur, pion caché, case libre), sans écriture ni diffusion ; le MJ n'est pas concerné (voir [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md)).

Une fois la carte publiée, le serveur met à jour l'historique des cases vues (`PartyVision`, verrou de ligne) puis diffuse sur `party:<id>:table` et sur l'écran TV :

- `token_moved`, **seulement si le pion se trouve sur une case actuellement visible** après le déplacement (rien sinon : ni identifiant, ni nom, ni case) ;
- `{ event: "fog_updated", map, tokens }`, envoyé seulement si ce que les joueurs voient a changé (cases visibles, cases vues ou pions visibles : un pion caché qui bouge ne produit aucune diffusion), où `map` est la carte filtrée (`width`, `height`, `cells` avec `nil` pour une case jamais vue, `fog`) et `tokens` les seuls pions visibles (`id`, `x`, `y`, `label`, sans `mine` : le flux est partagé). Le client remplace sa carte et ses pions.

Le même `fog_updated` part à chaque changement de présence d'un joueur (arrivée, départ, expiration par `PartyPresence.reap!`), à la publication de la carte et après une modification de la carte publiée. `map_updated` et `map_published` portent eux aussi la carte filtrée. Le flux MJ ne reçoit jamais de `fog_updated` : il garde la carte entière et les positions brutes.

## 3. Lancer de dés

| # | Émetteur → Récepteur | Contenu / effet |
|---|---|---|
| 1 | Client → Serveur | Demande de lancer par **requête HTTP** (CSRF, Pundit, membres de la partie uniquement ; jamais par le WebSocket) : `POST /parties/:party_id/dice_rolls` (lancer virtuel : composition, modificateur, avantage/désavantage sur un type de dé de la composition) ou `POST /parties/:party_id/physical_dice_rolls` (saisie physique : dés et valeurs lues, modificateur). La composition compte 10 dés au maximum, second jet de l'avantage compris ; au-delà, ou pour une valeur hors plage, le serveur répond 422 avec des messages en français, sans tirage ni écriture. Chaque compte est limité à **20 lancers par minute**, lancers virtuels et saisies physiques confondus : au-delà, le serveur répond 429 avec un message en français, sans tirage, écriture ni diffusion. |
| 2 | Serveur | Lancer virtuel : tire les dés par le moteur de règles (aucun résultat n'est accepté du client) et calcule le total avec le modificateur. Saisie physique : valide chaque valeur dans la plage de son dé, déduit la composition et calcule le total. Dans les deux cas le critique (20 ou 1 naturel du d20 conservé) est calculé par le serveur. |
| 3 | Serveur | Persiste l'entrée dans l'historique de la partie (auteur, composition, résultat, mode, horodatage). |
| 4 | Serveur → Clients | Diffuse l'événement `{ event: "dice_rolled", id, mode, author, author_dice_style, composition, modifier, advantage, advantage_sides, dice, total, critical, created_at }` sur les flux `party:<id>:gm` et `party:<id>:table` (`author` est le pseudo, jamais l'e-mail ; `author_dice_style` est `{ color, finish }`, deux noms d'une liste fermée). Le canal reste en réception seule : seul l'appel HTTP crée un lancer. |
| 5 | Client → Serveur | Lecture de l'historique par **requête HTTP** : `GET /parties/:party_id/dice_rolls` renvoie les 20 derniers lancers de la partie, du plus ancien au plus récent, au format de l'événement `dice_rolled` (membres de la partie uniquement). La popup les lit à l'ouverture de la page, puis ajoute chaque événement `dice_rolled` reçu, une seule fois par `id`. |

## 4. Création et génération asynchrone d'une partie

| # | Émetteur → Récepteur | Contenu / effet |
|---|---|---|
| 1 | MJ → Serveur | Validation de la dernière étape du parcours de création — la partie n'existe qu'à ce moment (univers, liste d'invités préparée, taille, X par section, **Pitch** — champ texte libre du MJ fourni en entrée à la génération de la bible, voir [`parties-et-generation.md`](parties-et-generation.md)). |
| 2 | Serveur | Crée immédiatement l'enregistrement de la `Party` avec un statut « en génération » et répond sans attendre la suite du traitement. |
| 3 | Serveur (job asynchrone) | Un job est mis en file : appel au service de génération IA pour produire la bible narrative (10 à 20 pages) à partir du Pitch, puis génération de la carte, des PNJ (générés à part par l'IA, 10 / 30 / 50 selon la taille choisie) et peuplement : pour chaque section (armes, créatures…), un nombre X d'éléments propre à la section, tirés du référentiel de l'`Universe` avec une pondération par la rareté et copiées dans la partie (voir [`parties-et-generation.md`](parties-et-generation.md), « Taille de partie et peuplement »). |
| 4 | Serveur → MJ | À l'issue du job (succès ou échec), le statut de la `Party` est mis à jour et un événement est diffusé sur le canal personnel du MJ pour notification en temps réel, sans qu'il ait besoin de rafraîchir la page. En cas d'échec, le MJ doit pouvoir relancer la génération. Le job ne modifie que les parties encore « en génération » (une partie annulée ou déjà réglée est ignorée sans erreur ni diffusion). L'événement est `{ event: "generation_ready" \| "generation_failed", party_id }` sur `PartyGenerationChannel`, flux personnel du MJ en réception seule. |

> **[TRANCHÉ]** L'écran d'atterrissage après l'étape 2 est l'**onglet Partie** de la nouvelle partie,
> au statut « en génération », et non la carte : c'est là que la progression par lot (bible, carte, PNJ, armes,
> créatures) est visible et que la relance est offerte. Voir [`parcours-et-ecrans.md`](parcours-et-ecrans.md).
> Le job diffuse une progression intermédiaire, lot par lot, et pas seulement un état final.

> **[À VALIDER — choix technique prestataire]** Pour un univers composé (multivers) ou issu d'un univers officiel, la copie du
> référentiel dans l'univers propre à la partie a lieu **à l'étape 2**, avant la mise en file du job : le peuplement de
> l'étape 3 lit l'univers copié, jamais le seed officiel.

## 5. Invitation et rattachement d'un joueur

| # | Émetteur → Récepteur | Contenu / effet |
|---|---|---|
| 1 | MJ → Serveur | Envoie une invitation, soit en saisissant l'identifiant lisible d'un utilisateur, soit en générant un lien ou code de partie partageable. |
| 2 | Serveur | Crée un enregistrement d'invitation. Si l'invitation cible un identifiant précis, un événement de notification est diffusé en temps réel sur le canal personnel de l'utilisateur invité. |
| 3 | Joueur → Serveur | Accepte l'invitation (depuis la notification ou en consommant le lien). |
| 4 | Serveur | Crée l'association `PartyMembership` (rôle joueur) et débloque l'accès à la `Party` pour ce compte, puis initie la création de sa fiche de personnage dans le cadre du référentiel de l'`Universe` de la partie. |

> **[TRANCHÉ]** L'étape 4 redirige vers un **écran de création de fiche en quatre
> étapes** — race, métier, répartition des 6 points, compétence bonus dans le pool commun (voir
> [`fiche-personnage.md`](fiche-personnage.md)) — et non vers la partie. Tant que la fiche n'est pas créée, la partie
> apparaît au tableau de bord du joueur avec l'état « invitation acceptée, fiche à créer ». La validation finale de
> la fiche est contrôlée côté serveur (total de 6 points, compétence bonus appartenant au pool).

## 6. Proposition d'une séance et réponses de présence

Voir la spécification complète dans [`planning-et-seances.md`](planning-et-seances.md).

| # | Émetteur → Récepteur | Contenu / effet |
|---|---|---|
| 1 | MJ → Serveur | Soumet une séance : date et heure, durée, lieu, message, et les réglages d'envoi (prévenir par e-mail, relancer les non-répondants). |
| 2 | Serveur | Vérifie que l'émetteur est bien le MJ de cette `Party` — un membre joueur est rejeté. Crée la `GameSession`, sans aucune réponse de présence : l'absence d'enregistrement vaut « sans réponse ». |
| 3 | Serveur (jobs) | Met en file l'envoi immédiat aux membres qui n'ont pas désactivé cette catégorie, et **programme** deux jobs futurs : relance des non-répondants 48 h avant, rappel de tous les participants 24 h avant. |
| 4 | Serveur → Clients | Diffuse la nouvelle séance sur le canal de la `Party` et sur le canal personnel de chaque membre, pour que le planning et l'onglet Partie se mettent à jour sans rechargement. |
| 5 | Joueur → Serveur | Répond présent / peut-être / absent, **depuis l'application ou depuis un lien de l'e-mail** (jeton signé à portée limitée, sans ouverture de session). |
| 6 | Serveur | Enregistre ou met à jour la `GameSessionAttendance` du membre. Une réponse par jeton est idempotente : un lien consommé deux fois n'enregistre qu'une réponse. |
| 7 | Serveur → Clients | Diffuse le décompte mis à jour à la partie, et le détail nominatif (MJ et joueurs), une seule fois, après validation de la transaction d'enregistrement (réalisation : `PlanningChannel`, voir ci-dessous). Notifie le MJ par e-mail (un envoi asynchrone par réponse enregistrée ou modifiée, jamais pour une réponse inchangée ou celle du MJ) si la catégorie « réponse d'un joueur » est activée chez lui. |
| 8 | MJ → Serveur | Modifie ou annule la séance. Un changement de date **réinitialise toutes les réponses**, reprogramme les rappels et redéclenche l'envoi ; une annulation **supprime les jobs programmés** — aucun e-mail ne doit partir après coup. |

> **[TRANCHÉ]** Réalisation de l'étape 7 : canal dédié `PlanningChannel` (paramètre `party_id`), réservé aux
> membres de la partie (MJ et joueurs acceptés ; rejet pour un anonyme, un écran TV, un non-membre, une invitation
> en attente ou une autre partie), en diffusion seule, sans aucune action. Flux unique `party:<id>:planning`, commun
> au MJ et aux joueurs : `PartyChannel` donne au joueur le seul flux `table`, qui porte la vue table de la carte.
> La diffusion part de `AttendanceAnswer.record` une fois la transaction validée. Message, liste blanche :
> `{ event: "attendance_updated", game_session_id, counts: { present, maybe, absent, no_response }, members: [{ pseudo, status }] }`,
> `status` valant `present`, `maybe`, `absent` ou `null` (« sans réponse »). Aucune adresse e-mail, aucun
> identifiant de compte ni identifiant lisible.

## 7. Ouverture du mode TV

Ce flux était supposé par le flux 1 sans être décrit. Voir [`vue-tv.md`](vue-tv.md).

| # | Émetteur → Récepteur | Contenu / effet |
|---|---|---|
| 1 | MJ → Serveur | Ouvre le mode TV de sa `Party` depuis l'onglet Partie (mutation HTTP, CSRF, autorisation). |
| 2 | Serveur | Génère le lien secret propre à la `Party` (12 h), remplace l'éventuel lien précédent et le retourne au MJ. Le MJ peut le couper, le régénérer ou le prolonger de 6 h. |
| 3 | Écran TV → Serveur | Ouvre le lien, sans compte. Un lien inconnu, expiré ou révoqué renvoie la même page « introuvable ». |
| 4 | Écran TV → Serveur | Ouvre l'abonnement au canal de la `Party` en réception seule (reprise au flux 1, étape 2). |
| 5 | Serveur → MJ | Diffuse l'état « TV connectée » (`tv_connected` de `presence_changed`, voir le flux 1), pour affichage dans le HUD du MJ ; à 11 h, signale au MJ que le mode TV se termine dans 1 h. |

Mise en œuvre du canal et des échéances :

- `TvChannel` (paramètre d'abonnement `party_id`) est en réception seule, sans méthode d'action. L'écran s'abonne au
  flux `tv:party:<id>:screen`, le MJ de la partie à `tv:party:<id>:game_master` ; un joueur, un étranger ou un lien
  inutilisable sont rejetés. Les deux flux ne se mélangent jamais.
- La connexion (`ApplicationCable::Connection`) est identifiée par `current_user` (session Devise) ou par `tv_link` :
  un écran présente son secret dans le paramètre de requête `tv_secret` (jamais dans un en-tête ni un cookie). Un secret
  inconnu, expiré ou d'un lien coupé est refusé.
- À l'échéance moins 1 h, un job diffuse `{ "event": "tv_ending_soon" }` aux deux flux ; seul le message du MJ porte
  `"extendable": true`. À l'échéance, un job révoque le lien et ferme les abonnements de l'écran
  (`remote_connections.where(current_user: nil, tv_link: lien).disconnect`). Chaque job reçoit l'échéance pour
  laquelle il a été programmé et ne fait rien si le lien a été coupé, remplacé ou prolongé depuis : la prolongation, la
  régénération et la coupure ne suppriment pas les jobs, elles les rendent inoffensifs (ADR-13).
- Une prolongation réussie (`POST …/tv_link/extend`) diffuse `{ "event": "tv_extended" }` sur le flux de l'écran, sans
  échéance ni autre donnée (l'écran retire son bandeau « fin dans 1 h »), et `{ "event": "tv_extended", "expires_at":
  <nouvelle échéance UTC ISO 8601> }` sur le flux du MJ. Refusée (joueur, CSRF absent, aucun lien), elle ne diffuse rien.
- **État initial de l'écran.** À l'abonnement d'un écran valide, `TvChannel` transmet à cet abonné seul (jamais diffusé) `{ "event": "initial_state", "party": { "name", "mode" }, "map", "tokens", "rolls" }`, construit par `TvProjection` : `map` (grille et cases, sans point de départ) et `tokens` (`{ id, x, y, label }`) n'existent que si la carte est publiée ; `rolls` contient les 10 derniers lancers, du plus ancien au plus récent, sous la forme des événements `dice_rolled`.
- **Diffusion vers l'écran.** Un point unique, `TvScreenBroadcast`, appelé après l'enregistrement par les points de diffusion existants, n'envoie vers `tv:party:<id>:screen` que si la partie a un lien utilisable : `dice_rolled` (même forme que pour la table), `token_moved` `{ token_id, x, y }` et `map_updated` `{ map, tokens }` (carte publiée seulement), `map_published` `{ map, tokens }`. Rien de ce qui est réservé au MJ n'atteint ce flux (modification d'une carte non publiée, point de départ). Le canal reste sans méthode d'action.

## 8. Combat et créatures sur la carte **[TRANCHÉ]**

Toutes les mutations du combat passent par HTTP (CSRF, Pundit, 404 hors partie) ; les canaux restent en réception seule.

- `combat_updated` après chaque changement de l'ordre (démarrage, tour suivant, réordonnancement, ajout ou retrait, fin) : `GmProjection.combat` sur `party:<id>:gm` (tout : initiative, égalités, PV, état, actions, déplacement), `TableProjection.combat` sans `me` sur `party:<id>:table` (round, participants `id`, `name`, `kind`, `current`), `{ event, initiative }` vers les écrans TV (`TvProjection.initiative`, même contenu). Une créature dont la case n'est pas visible des joueurs n'apparaît ni sur la table ni sur la TV. `combat` (ou `initiative`) vaut `null` une fois le combat terminé.
- Dégâts, soins, actions cochées et déplacement en combat ne changent pas l'ordre public : seul le flux du MJ reçoit `combat_updated`.
- Chaque joueur qui combat reçoit en plus, sur le canal `PlayerCombatChannel` (flux `party:<id>:player:<id du compte>` ; abonnement réservé aux membres de la partie, seul un joueur reçoit un flux), `combat_updated` avec `TableProjection.combat` et sous `me` ses propres PV, état, actions et déplacement, à chaque changement du combat. Jamais les valeurs d'un autre participant.
- `creature_tokens_updated` : toutes les instances au MJ (`id`, `x`, `y`, `label`, `hit_points`) ; à la table et à la TV, seulement quand ce qu'elles voient change, les instances sur une case visible (`id`, `x`, `y`, `label`). `fog_updated` porte aussi `creature_tokens`, et renvoie l'ordre du combat quand un combat est actif.
- L'état initial de `PartyChannel` porte `combat` (projection du rôle) pendant un combat et `creature_tokens` quand il y en a ; celui de la TV porte `initiative`.
