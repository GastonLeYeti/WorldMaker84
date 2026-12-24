# Création et génération procédurale d'une partie

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Règles fonctionnelles

- Une `Party` est créée par un MJ et rattachée à un `Universe` — existant, officiel, composé à partir de plusieurs univers officiels (multivers) ou vierge (voir [`univers-et-referentiels.md`](univers-et-referentiels.md)). Elle passe par les statuts **« en génération »**, **« prête »**, **« échec »**, et peut être **fermée** par son MJ (voir § Fermeture d'une partie).
- La génération produit automatiquement :
  - une **bible narrative** d'introduction (texte généré par IA à partir du Pitch saisi par le MJ, voir ci-dessous) ;
  - une **carte principale** avec villes ;
  - des **PNJ**, générés à part par l'IA, en nombre fixé par la taille de partie (voir § Taille de partie et peuplement) ;
  - un **peuplement** d'armes et de créatures tirées du référentiel de l'`Universe` et copiées dans la partie (voir § Taille de partie et peuplement, [`creatures.md`](creatures.md) et [`armes-et-inventaire.md`](armes-et-inventaire.md)).

**[OBLIGATOIRE]** L'intégralité de ce traitement est exécutée de façon **asynchrone**, jamais dans le cycle de la requête de création — voir le déroulé complet dans [`flux-temps-reel.md`](flux-temps-reel.md), flux 4.

## Fermeture d'une partie

- **[TRANCHÉ]** Seul le MJ d'une partie peut la fermer.
- **[TRANCHÉ]** Une partie fermée ne compte plus comme **active** : un MJ doit avoir fermé toutes les parties qu'il
  mène pour pouvoir supprimer son compte (voir [`comptes-utilisateurs.md`](comptes-utilisateurs.md) § Suppression
  du compte).
- **[TRANCHÉ]** Seule une partie **« prête »**, en préparation ou en cours de jeu, peut être fermée. La fermeture est
  **définitive** : une partie fermée ne peut pas être rouverte.
- **[TRANCHÉ]** Avant de fermer, le MJ confirme dans une fenêtre en **ressaisissant le nom de la partie**.
- **[TRANCHÉ]** À la fermeture, la partie passe **en archive** pour le MJ et tous les joueurs : plus rien n'y est
  modifiable ni ne peut avancer. Les écrans TV appairés sont déconnectés et leur jeton révoqué ; les séances
  planifiées à venir sont annulées. Un **e-mail de clôture est toujours envoyé aux joueurs**, quels que soient leurs
  réglages de notification.
- **[TRANCHÉ]** Une partie archivée reste listée dans un historique « Archives » et s'ouvre en **lecture seule** :
  bible, fiches et carte **entièrement dévoilée pour tous**, sans brouillard. Le MJ garde en plus la lecture du Guide
  du MJ et des référentiels de la partie (créatures, PNJ, armes…). Aucune action n'est possible : ni dés, ni combat,
  ni modification.
- **Mise en œuvre serveur** : la fermeture est la colonne `parties.closed_at` (date UTC posée par le serveur, `NULL`
  tant que la partie est ouverte), et non un quatrième statut : une partie fermée garde le statut « prête ». Elle est
  irréversible (aucune route de réouverture, la date ne peut plus changer) et n'est jamais un paramètre de requête.
  L'action est `POST /parties/:party_id/close` avec le paramètre `name_confirmation` : partie chargée par la portée
  de `PartyPolicy` (404 hors de ses parties), `PartyPolicy#close?` réservé au MJ de la partie (404 pour un joueur), puis
  422 avec le message de `config/locales/fr.yml` si la partie n'est pas « prête » ou est déjà fermée, ou si le nom
  ressaisi n'est pas exactement celui de la partie.
- **Verrou lecture seule** : le concern `PartyScoped` refuse (403), avant l'action, toute requête autre que GET/HEAD
  portant sur une partie fermée ou une de ses ressources, pour le MJ comme pour les joueurs ; `PartyPolicy#update?` et
  `#destroy?` sont faux pour une partie fermée. Chaque épic qui livre une ressource de partie hérite de ce verrou.
- **Lectures** : `Party.archived_for(user)` (parties fermées dont le compte est membre, tout rôle),
  `Party.in_progress_for(user)` (parties non fermées dont il est membre) et `Party.active_led_by(user)` (parties non
  fermées dont il est MJ, pour la suppression du compte).
- L'action « Fermer la partie » n'est présente sur aucune planche.

## Annulation et suppression d'une partie

- **[TRANCHÉ]** Le MJ peut **annuler** une partie « en génération » : elle disparaît et n'est plus mentionnée nulle
  part, ni en archive ni dans un historique.
- **Mise en œuvre serveur** : `POST /parties/:party_id/cancel` (HTTP, CSRF, `PartyPolicy#cancel?` réservé au MJ de la
  partie ; 404 pour tout autre compte). La requête est refusée (422, `parties.cancel.errors.not_generating`) si la
  partie n'est plus « en génération », même forgée. L'annulation (`PartyCancellation`) supprime en une transaction la
  partie et tout ce qui lui est propre (appartenances, invitations, lien TV, séances, fiches, carte et pions) ; comptes et autres parties sont intacts. Un
  job de génération encore en file ne trouve plus la partie et se termine sans effet ni notification.
- **[TRANCHÉ]** Le MJ peut **supprimer** une partie en « échec » (échec de la génération de la bible ou d'un autre
  élément) : injouable, elle n'est pas gardée en archive.
- **Mise en œuvre serveur** : `POST /parties/:party_id/delete` (HTTP, CSRF, `PartyPolicy#delete_failed?` réservé au MJ
  de la partie ; 404 pour tout autre compte). La requête est refusée (422, `parties.delete.errors.not_failed`) si la
  partie n'est pas en « échec », même forgée, et la partie reste inchangée. La suppression (`PartyDeletion`) retire en
  une transaction la partie et tout ce qui lui est propre (appartenances, invitations, lien TV, séances, fiches, carte
  et pions) ; comptes, autres parties et univers sont intacts. Aucune archive ni trace ne subsiste ; la partie
  répond 404 ensuite et n'apparaît plus dans aucune liste.

## Pitch et Bible : deux objets distincts

**[TRANCHÉ]** Le cahier initial ne distinguait pas la saisie du MJ du texte produit par l'IA ; les deux sont désormais des objets séparés :

- Le **Pitch** est un champ texte libre, écrit par le MJ à l'étape Calibrage du parcours de création (aussi détaillé qu'il le souhaite, y compris vide). C'est l'entrée fournie au service de génération IA — voir [`architecture.md`](architecture.md) pour l'interface interne d'abstraction du fournisseur.
- La **Bible** reste le texte **généré par l'IA à partir du Pitch**. **[TRANCHÉ]** Elle se compose de **deux livrets distincts**, produits par la même génération :
  - le **Livret d'univers** — 10 à 20 pages, le préquel et le monde, **lisible par les joueurs** dans leur onglet Bible ;
  - le **Guide du MJ** — la conduite de campagne : comment amener les joueurs dans l'univers, ce qu'il faut révéler et quand. **Il ne quitte jamais le MJ.**

**[TRANCHÉ]** **Signalement** : une mention discrète figure sur le Livret d'univers et sur le Guide du MJ : « Texte généré à partir du Pitch, relu par le MJ ».

**[OBLIGATOIRE]** Le Guide du MJ n'est jamais transmis à un client joueur, même masqué visuellement : le filtrage est fait côté serveur, comme toute donnée réservée au MJ (voir [`securite.md`](securite.md)).

**[OBLIGATOIRE]** Le Pitch reste entièrement à la main du MJ et indépendant du référentiel structurel de l'univers de départ : le MJ peut librement enrichir le contenu de sa partie (ex. ajouter des zombies à un univers Far-West officiel) sans contrainte de « pureté de genre » imposée par le système. Le Pitch reste modifiable après la création de la partie, sans que cette modification ne redéclenche automatiquement une régénération de la bible.

Le Pitch est modifiable par le **MJ de la partie seul** (un joueur ou un étranger reçoit la même réponse qu'une partie inexistante), uniquement par une requête HTTP protégée par CSRF qui n'accepte que ce champ : le statut, la Bible et l'univers ne sont jamais écrits par cette action, et l'enregistrer ne met aucune génération en file. Sa seule contrainte est une **borne technique de 20 000 caractères** (colonne `parties.pitch`, `Party::PITCH_MAX_LENGTH`, doublée d'une contrainte `CHECK` en base) : largement au-delà d'un pitch détaillé (environ 3 000 mots), elle ne limite que la taille du texte stocké et de l'entrée transmise à la génération ; au-delà, le Pitch est refusé avec un message et la valeur précédente est conservée. Le Pitch est stocké tel que saisi et toujours affiché échappé.

**[TRANCHÉ] Brouillon et version publiée.** Le Pitch que le MJ édite est son **brouillon** (`parties.pitch`), entrée de la génération. Les joueurs ne lisent jamais ce brouillon, seulement la **version publiée**, stockée à part (`parties.published_pitch`, même borne de 20 000 caractères, avec sa date de publication `parties.pitch_published_at`, en UTC) :

- **Privé par défaut** : tant que le MJ n'a jamais publié, aucune version publiée n'existe (les deux colonnes sont `NULL`, y compris pour les parties antérieures) et rien du Pitch n'est transmis à un joueur, ni en HTML, ni en JSON, ni sur un canal, même masqué.
- **Publication** : réservée au MJ de la partie (`POST /parties/:id/pitch/publish`, CSRF, `PartyPolicy#publish_pitch?`, 404 pour un joueur ou un étranger, refusée sur une partie fermée). Elle copie le brouillon courant comme version publiée et date la publication ; elle n'écrit ni le brouillon, ni le statut, ni l'univers, ni la Bible, et ne met aucune génération en file. Aucun paramètre de la requête n'est lu.
- **Version figée** : modifier ensuite le brouillon ne change pas la version publiée ; les joueurs ne voient les changements qu'après une nouvelle publication.
- **Republication** : le MJ peut publier de nouveau à tout moment ; la version publiée est remplacée par le brouillon courant. Seule la dernière version publiée est conservée.
- **Publication définitive** : aucune route ni action ne supprime la version publiée ni ne rend le Pitch de nouveau privé (le modèle refuse de la remettre à `NULL`, et une contrainte `CHECK` lie le texte publié à sa date).
- **Lecture** : côté joueur, `TableProjection.pitch` ne sert que le texte publié et sa date (`nil` tant que rien n'est publié) ; côté MJ, `GmProjection.pitch` sert le brouillon, la version publiée, sa date et l'état de publication : jamais publié, publié à jour, ou brouillon différent de la version publiée. Le Pitch n'apparaît pas sur la vue TV.

**[TRANCHÉ]** Le Livret d'univers est **révélé chapitre par chapitre par le MJ** au fil de la campagne : le livret
est découpé en chapitres stables dès la génération, le MJ ouvre chaque chapitre quand il le décide, et un joueur ne
reçoit que les chapitres révélés — le filtrage des chapitres non révélés est fait côté serveur.

> **Conséquence pour le chiffrage** : la génération produit deux textes, donc deux appels au service IA (ou un
> appel à sortie structurée en deux parties) et deux périmètres de lecture distincts.

> **Non maquetté** : l'écran de modification du Pitch après création. La maquette l'annonce sous le champ Pitch du
> Calibrage (« modifiable ensuite, sans relancer la génération »). L'onglet Partie du MJ porte un bloc « Pitch », placé
> juste sous le statut de génération, dont l'unique action « Modifier le pitch » mène à la page d'édition réservée au
> MJ (`/parties/:id/pitch/edit`) ; cette page reprend le champ de la planche Création 3 et sa mention, et offre un
> retour vers l'onglet Partie. L'onglet Partie du joueur n'y donne aucun accès. L'action explicite « Régénérer la
> bible », distincte, relève de l'épic Bible narrative IA.

> **Non maquetté** : le bloc « Joueurs et invitations » de l'onglet Partie du MJ, placé juste sous les membres de la
> partie. Il réunit l'invitation par identifiant lisible, la liste préparée à la création (« Inviter » ou « Retirer »
> pour chaque personne), les invitations en attente (révocables tant que la personne n'a pas répondu) et le code de
> partie (copier, régénérer, révoquer). Seuls les joueurs qui ont rejoint la partie comptent dans les 10 places : une
> invitation en attente n'en réserve aucune, et le bloc le dit. Table complète : l'invitation est désactivée, motif
> écrit. Partie fermée : le bloc est en lecture seule.

## Parcours de création

La création est un parcours en **trois étapes**, une par écran, avec un état réel par étape.

**[TRANCHÉ]** La partie **n'existe qu'à la validation du MJ en fin de parcours** : tant que le MJ n'a pas validé la
dernière étape, aucune partie n'est créée. **Aucune invitation n'est envoyée à la création** : le MJ envoie les
invitations ensuite, depuis l'onglet Partie.

1. **Univers** — trois points de départ : un des **univers officiels**, une **composition multivers**, ou l'**univers vierge**. Chaque univers est **unique à une partie** : l'étape ne propose jamais un univers d'une partie existante, et regénérer un univers avec les mêmes paramètres produit un univers neuf avec une autre carte de base. Les univers officiels annoncent leurs 6 races pour que le choix soit informé. Le choix d'un univers officiel précise que son référentiel sera **copié** dans un univers propre à la partie.
2. **Joueurs** — **[TRANCHÉ]** une **simple liste** d'invités préparée par le MJ, jusqu'à 10 ; rien n'est envoyé à cette étape. Les invitations (par identifiant lisible ou par code de partie partageable) partent ensuite depuis l'onglet Partie.
3. **Calibrage** — nom de la partie, **Pitch** (voir ci-dessus), taille petite / moyenne / grande (10 / 30 / 50 PNJ générés), nombre **X** d'éléments tirés pour chaque section du référentiel (voir § Taille de partie et peuplement), récapitulatif.

Le choix « composer un univers » insère une étape **« Composer un univers (multivers) »** juste après l'étape Univers : le MJ active des univers officiels sources, pioche races, métiers et armes élément par élément, et voit les doublons de nom résolus selon la règle de [`univers-et-referentiels.md`](univers-et-referentiels.md). Le stepper reste à trois étapes : il s'agit d'un détail de l'étape Univers.

**[TRANCHÉ]** Le choix d'un **univers vierge** insère une étape supplémentaire « Peupler l'univers » entre Joueurs et Calibrage : **races, métiers, armurerie, créatures**. Le **peuplement partiel est accepté** — le MJ peut ouvrir la partie avec deux races et un métier, et compléter depuis l'onglet Univers en cours de campagne. Rendre cette étape bloquante obligerait le MJ à inventer un référentiel entier avant d'avoir joué une seule séance.

> Les compétences formant un pool global (voir [`univers-et-referentiels.md`](univers-et-referentiels.md)), il n'y a
> rien à créer ni à importer pour elles à cette étape : l'écran l'indique en clair (« Compétences : déjà
> disponibles »). Chaque race créée ici porte ses modificateurs et sa compétence raciale, sur le même schéma que
> dans l'onglet Univers.

**[TRANCHÉ]** Une partie à **univers vierge** ne contient **rien de tiré** : le peuplement ne produit aucune arme
ni créature, et le MJ choisit lui-même les éléments qu'il veut mettre, dans les univers (étape « Peupler l'univers »
puis onglet Univers).

**[TRANCHÉ]** La validation de la dernière étape ouvre **l'onglet Partie** de la nouvelle partie, au statut « en génération », et non la carte : c'est l'endroit unique où suivre la progression lot par lot (bible, carte, PNJ, armes, créatures) et relancer en cas d'échec.

## Taille de partie et peuplement

**[TRANCHÉ]** Règles de la génération des PNJ et du peuplement :

- **Taille de partie = nombre de PNJ** : petite, moyenne ou grande donne **10, 30 ou 50 PNJ**. Les PNJ ne sont pas
  tirés du référentiel : ils sont **générés à part, par l'IA** (fournisseur différé, voir § Génération IA).
- **Un X par section** : pour **chaque section** du référentiel de l'univers (armes, créatures…), la génération tire
  un nombre **X propre à cette section**, réglé par le MJ au Calibrage **de 0 à « tout »**, **50 par défaut**, et
  plafonné au nombre d'éléments disponibles dans la section (50 par défaut donne donc toute la section si elle en
  contient moins). Ce X est indépendant de la taille de partie.
- **Tirage pondéré par la rareté** : **commun 50, peu commun 25, rare 15, épique 7, légendaire 3**. Ces
  poids vivent dans le fichier de configuration **`config/rarity_weights.yml`**, modifiable par la cliente ; le code
  n'en contient aucun en dur.
- **Copie dans la partie** : les éléments tirés sont **copiés dans la partie** ; le MJ peut modifier ces copies sans
  toucher à l'univers. Elles sont **visibles du MJ seul** — les joueurs y accèdent par l'inventaire et le combat.
- **Aucun placement automatique** : les créatures tirées ne sont pas posées sur la carte ; le MJ les place lui-même.
- **Univers vierge** : rien n'est tiré (voir § Parcours de création).

## La carte, en trois temps

La génération initiale produit une carte, mais le cahier ne décrivait ni comment en produire une sur une partie qui n'en a pas, ni comment la modifier. Le parcours maquetté :

1. **Générer ou partir d'une grille vide** — réglages de dimensions, ambiance, nombre de villes (2 au maximum, voir [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md)), densité d'obstacles, avec aperçu du tirage et possibilité de retirer.
2. **Retoucher dans l'éditeur** — terrains, murs, villes et bâtiments, point de départ, gomme, annuler / rétablir.
3. **Publier aux joueurs** — **[TRANCHÉ]** action explicite du MJ. Tant qu'il ne l'a pas faite, la carte porte le statut « non publié » et reste invisible des joueurs ; l'éditeur ne modifie pas en direct ce que voient les joueurs avant publication.

## Génération IA

Le fournisseur d'intelligence artificielle utilisé pour la génération de la bible n'est pas figé : le choix se porte sur le fournisseur le plus performant disponible au moment de l'implémentation. L'appel doit être **abstrait derrière une interface interne** (voir [`architecture.md`](architecture.md)) pour rester interchangeable sans réécriture du reste du code.

> **[DIFFÉRÉ]** Fournisseur définitif de génération IA, et format exact des prompts. Décision volontairement repoussée : le branchement de la génération de bible sera traité en dernier lot, une fois le reste de l'application implémenté — pas un prérequis pour démarrer le développement.
