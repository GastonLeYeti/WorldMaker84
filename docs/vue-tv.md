# Vue TV (affichage collectif)

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Un client supplémentaire, **sans compte utilisateur associé**, peut rejoindre une `Party` en lecture seule pour un affichage collectif (téléviseur ou écran partagé) — destiné à un groupe jouant autour d'une même table.

## Règles fonctionnelles

- Authentifié par un **lien secret** propre à la `Party` (pas de connexion à un compte) — voir [`flux-temps-reel.md`](flux-temps-reel.md), flux 1 et flux 7.
- Reprend la **vue joueurs** de la carte : brouillard de guerre cumulé de la `Party` (voir [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md)). **[TRANCHÉ]** Cette vue est une union de la vision de tous les personnages joueurs connectés — la TV n'a pas de règle d'affichage spécifique, elle applique exactement la même logique que l'écran de n'importe quel joueur. Le serveur ne lui envoie que la carte filtrée (`width`, `height`, `cells` avec `nil` pour une case jamais vue, `fog`) et les pions sur une case actuellement visible ; l'événement `fog_updated` remplace la carte et les pions de l'écran, et `token_moved` ne lui parvient que pour un pion visible. Le brouillard est dessiné comme sur l'écran d'un joueur : opaque sur une case jamais vue, grisé sur une case déjà vue.
- **N'affiche ni fiche de personnage, ni information réservée au MJ.** **[TRANCHÉ]** La TV n'affiche **aucun PV et aucun état de personnage** (ni « Blessé », ni « Critique », ni « À terre »). Elle affiche :
  - la carte publique ;
  - les pions ;
  - en combat, l'ordre d'initiative, **noms seulement**.
- Rejoint le même canal temps réel que le MJ et les joueurs, pour une mise à jour instantanée des déplacements et de l'état de la carte.
- Tant qu'au moins un écran est abonné au canal et que son lien est utilisable, le MJ voit « TV connectée » dans la barre de partie ; un joueur ne le voit jamais. Cette présence est suivie côté serveur (abonnement rafraîchi par un minuteur, expiration au bout de 90 s) — voir [`flux-temps-reel.md`](flux-temps-reel.md), flux 1.
- **[OBLIGATOIRE]** L'écran TV n'expose **aucun contrôle** : ni bouton, ni lien, ni saisie. Il est en lecture stricte, pour qu'une manipulation accidentelle sur l'écran de la pièce ne puisse rien modifier.
- **[OBLIGATOIRE]** La vue TV réserve un bandeau à l'historique groupé des derniers lancers de dés de la partie, pour que le résultat d'un jet soit lisible de loin.

## Lien du mode TV **[TRANCHÉ]**

Il n'y a ni code d'appairage ni page d'appairage : le MJ ouvre le mode TV depuis un **lien secret**.

- Depuis **l'onglet Partie**, le MJ ouvre le mode TV dans un nouvel onglet, qu'il projette sur l'écran de la pièce.
  L'adresse a la forme `/tv/<date>-<nom-de-la-partie>-<secret>`. La date et le nom sont décoratifs ; seul le secret
  donne accès. Le MJ peut **copier le lien** pour le partager (par exemple à un joueur à distance).
- **[OBLIGATOIRE]** Le secret compte au moins 32 caractères, est tiré d'une source cryptographique sûre et n'a aucun
  lien avec le nom ni la date. Il est stocké haché et comparé à temps constant.
- **[OBLIGATOIRE]** Un **seul lien est actif** par partie. Le MJ peut le **couper** ou le **régénérer** ; le nouveau
  lien remplace l'ancien. Un lien inconnu, expiré ou révoqué mène toujours à la même page « introuvable », sans
  révéler si la partie existe.
- **Durée de vie de 12 h.** À 11 h, une alerte s'affiche **dans l'interface du MJ** : « le mode TV va prendre fin
  dans 1 h, voulez-vous le prolonger ? » — oui : le lien est prolongé de 6 h ; non : il prend fin à l'échéance.
  **Seul le MJ peut prolonger** (mutation HTTP avec CSRF et autorisation). L'écran TV affiche seulement un bandeau
  « fin du mode TV dans 1 h ». À l'échéance, les abonnements sont fermés.
- **[OBLIGATOIRE]** Le lien ne donne accès à aucune autre partie et ne permet jamais d'émettre un événement de
  mutation sur le canal temps réel : l'abonnement est en réception seule. La **fermeture de la partie** révoque le
  lien (même effet que « couper »), ferme les abonnements des écrans connectés et empêche d'ouvrir ou de régénérer un
  lien pour cette partie. Le lien révoqué répond le même 404 qu'un lien inconnu ; les jobs programmés du lien
  (signal « fin dans 1 h », échéance) deviennent sans effet. Le lien d'une autre partie n'est jamais touché.
- **[OBLIGATOIRE]** La page envoie `Referrer-Policy: no-referrer`, porte un titre générique sans nom de partie et
  n'est pas indexable, pour que le lien ne fuite pas par les aperçus ou les journaux d'autres sites.
- Le MJ gère le lien par quatre actions HTTP en JSON, réservées au MJ de la partie (CSRF, `PartyPolicy#manage_tv_link?`) :
  `POST /parties/:party_id/tv_link` (ouvrir, remplace le lien actif), `POST …/tv_link/regenerate` (régénérer),
  `POST …/tv_link/extend` (prolonger de 6 h, sans plafond ni délai minimal) et `DELETE …/tv_link` (couper). Ouvrir et
  régénérer renvoient `{ "url", "expires_at" }` : l'URL, seule occasion où le secret est lisible, n'est plus
  récupérable ensuite. Prolonger renvoie `{ "expires_at" }` et diffuse `{ "event": "tv_extended" }` à l'écran (pour
  qu'il retire son bandeau) et `{ "event": "tv_extended", "expires_at" }` au MJ ; une prolongation refusée ne diffuse
  rien. Un joueur est refusé, un étranger reçoit un 404.
- Le MJ lit l'état du lien par `GET /parties/:party_id/tv_link` (JSON, MJ de la partie seulement) : `{ "active": true,
  "expires_at": <UTC ISO 8601> }` si un lien utilisable existe, `{ "active": false }` sinon (aucun lien, lien coupé ou
  expiré). **[OBLIGATOIRE]** La réponse ne contient jamais l'URL, le secret ni son empreinte.
- La page publique est `GET /tv/:slug` (aucune autre méthode n'est routée). Le secret est le dernier segment du slug,
  après le dernier tiret. Le lien inconnu, expiré, coupé ou remplacé renvoie la même page 404. La page envoie
  `Referrer-Policy: no-referrer`, `X-Robots-Tag: noindex, nofollow` et `Cache-Control: no-store`, et son titre est
  « Écran de jeu ». Le journal des requêtes remplace le slug par `[FILTERED]` (le même filtre masque le jeton de `/seances/reponse/…`).
- Le HUD du MJ affiche l'état « TV connectée » dès qu'un écran est connecté.

## Contenu de l'écran **[TRANCHÉ]**

L'écran reçoit ses données par `TvChannel` uniquement (la page ne contient que l'identifiant de la partie et les textes) :

- un **en-tête** (`TvHeader`) : nom de la partie en titre de page et mode de jeu en toutes lettres ;
- la **carte publique** en lecture seule, avec ses pions (un pion = identifiant, case, nom du personnage), dessinée avec le canevas de l'île de carte, sans contrôle ni élément focusable ; tant qu'aucune carte n'est publiée, l'écran affiche un texte d'attente et ne reçoit ni carte ni pion ;
- le **bandeau des lancers** (`TvRollBand`) : les 10 derniers lancers, le plus récent en premier, auteur par son pseudo et total ; jamais de Défense ni de verdict.

Gabarit 1280 × 720, texte de 24 px au moins. `TvProjection` (`app/projections`) est la liste blanche de ce qui part vers un écran : aucun PV, état, Défense, verdict, point de départ, brouillon, e-mail ni identifiant de compte.
