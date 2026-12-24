# Carte, pions et brouillard de guerre

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Grille et pions

La carte repose sur une **grille carrée** (retenue pour sa simplicité d'implémentation par rapport à une grille hexagonale ou une carte en coordonnées libres). Chaque personnage joueur et PNJ est représenté par un pion déplaçable sur cette grille, avec synchronisation en temps réel des déplacements entre tous les participants connectés — voir le déroulé complet dans [`flux-temps-reel.md`](flux-temps-reel.md), flux 2.

**[TRANCHÉ]** L'**étiquette** d'un pion de joueur est le **nom du personnage** de la fiche (30 caractères au plus, voir [`fiche-personnage.md`](fiche-personnage.md)), jamais le pseudo ni l'adresse e-mail du compte.

**[TRANCHÉ]** Déplacement d'un pion : mutation HTTP `PATCH /parties/:party_id/token_positions/:id` (corps `{x, y}`, CSRF, Pundit). Le MJ déplace tout pion de sa partie, y compris avant la publication de la carte ; un joueur déplace uniquement le pion de son personnage, et **seulement une fois la carte publiée** : avant la publication, sa demande reçoit un 404 sans motif ni donnée de carte, et rien n'est diffusé. La case doit être dans la grille, ni un mur, ni occupée par un autre pion (422 avec motif) ; aucune limite de distance à ce stade.

**[TRANCHÉ]** Une case ne porte qu'un seul pion : l'unicité est garantie en base par un index unique sur `(map_state_id, x, y)`. Une collision, même concurrente, renvoie un **422** — jamais un 500 ni un 409 — pour le déplacement, la pose initiale des pions, l'enregistrement de la carte et l'éditeur. Une coordonnée mal formée (zéro en tête comme « 08 », ou valeur non entière) renvoie aussi un 422.

**[TRANCHÉ]** La grille va de **1 × 1 à 100 × 100** cases (largeur et hauteur, bornes incluses).

**[TRANCHÉ]** À la génération ou à la création d'une grille vierge, le MJ choisit parmi trois tailles prédéfinies, **30 × 20, 40 × 30 et 60 × 40**, ou une taille **personnalisée** dont il saisit la largeur et la hauteur (de 1 à 100 chacune) ; le serveur applique les bornes, l'écran ne fait que les afficher et reporte le message de l'erreur près du champ en cause.

**[TRANCHÉ]** Les fiches sans pion reçoivent leur pion dès que la carte a un point de départ, indépendamment de la publication : à l'enregistrement de la carte si le point de départ existe déjà, sinon à la pose du point de départ dans l'éditeur. Le pion est posé sur le point de départ ou, s'il est occupé, sur la case libre la plus proche. Une fiche déjà dotée d'un pion n'est ni déplacée ni dupliquée.

**[TRANCHÉ]** Si une fiche sans pion ne peut pas être placée (point de départ occupé et aucune case praticable libre), l'enregistrement de la carte est refusé avec un message demandant au MJ de libérer de la place ; rien n'est écrit, ni carte ni pion. Cette règle ne s'applique pas à la création d'une fiche : une fiche créée sans case libre reste sans pion.

**[TRANCHÉ]** **Zoom de la carte.** C'est un réglage d'affichage local au navigateur, de 50 % à 200 %, sans aucune donnée serveur : il ne change ni la carte, ni les pions, ni le brouillard.

## Création et édition de la carte

La génération initiale d'une partie produit une carte, mais une partie peut aussi en être dépourvue, et une carte
doit pouvoir être retouchée. Le parcours retenu, en trois temps, est détaillé dans
[`parties-et-generation.md`](parties-et-generation.md) :

1. **Générer ou partir d'une grille vide** — dimensions, ambiance, nombre de villes (**2 au maximum**), densité d'obstacles, avec aperçu du tirage et possibilité de retirer.
   Une carte contient au plus largeur × hauteur villes (une par case) : au-delà, l'aperçu et l'enregistrement sont refusés en 422, avec `field_errors["cities"]` et un message distinct de « 0 à 2 » ; le nombre de villes n'est jamais réduit en silence. **[TRANCHÉ]**

**[TRANCHÉ]** Les ambiances de génération sont, dans cet ordre : **Forêt** (`forest`), **Souterrain** (`underground`), **Côte** (`coast`), **Cité** (`city`) et **Ruines** (`ruins`). D'autres ambiances pourront être ajoutées plus tard ; les clés techniques ci-dessus sont la référence côté serveur.
2. **Retoucher dans l'éditeur** — terrains, murs, villes et bâtiments, point de départ, gomme, annuler / rétablir, et bascule de l'historique de brouillard.
3. **Publier aux joueurs** — **[TRANCHÉ]** action explicite du MJ : tant qu'il ne l'a pas faite, la carte porte le statut « non publié » et reste invisible des joueurs (et de la vue TV). Techniquement : la colonne `map_states.published_at` (UTC) est vide à la création ; l'action est `POST /parties/:party_id/map/publish` (MJ seul, 404 pour tout autre) ; elle est idempotente et ne se défait pas.

Côté serveur, l'éditeur est `PATCH /parties/:party_id/map` (MJ seul, 404 pour tout autre, CSRF, partie fermée refusée en 403) : un lot `changes: [{x, y, kind}]` (`kind` parmi `empty` — la gomme —, `terrain`, `wall`, `city`, `building`) et / ou `start_point: [x, y]`. Le lot est **tout ou rien** : une case hors grille, un type inconnu, un lot de plus de 10 000 changements (le nombre de cases de la plus grande grille), plus de 2 villes, un point de départ hors grille ou sur un mur, une largeur ou une hauteur hors de 1 à 100 donnent un 422 `{errors}` en français, sans rien écrire ni diffuser. Poser le point de départ donne leur pion aux fiches qui n'en ont pas (service de placement de l'enregistrement de la carte), dans la même transaction ; s'il ne reste aucune case libre, la pose est refusée (422), le point de départ et les pions restent inchangés. **[TRANCHÉ]**

L'aperçu (`POST /parties/:party_id/map_preview`) et l'enregistrement (`POST /parties/:party_id/map`) d'une carte répondent à un réglage invalide par un 422 `{errors, field_errors}` : `errors` est la liste à plat des messages en français ; `field_errors` est un objet dont les clés (`width`, `height`, `ambiance`, `cities`, `density`, `seed`) sont les paramètres fautifs et les valeurs les listes de leurs messages. Une erreur qui ne vise aucun champ (mode inconnu, carte déjà enregistrée en 409, plus de place pour les pions) n'apparaît que dans `errors`. **[TRANCHÉ]**

Dans l'éditeur, le MJ voit la carte **sans aucun brouillard** : l'édition suppose la vision totale.

## Brouillard de guerre

**[OBLIGATOIRE]** Le brouillard de guerre est calculé **exclusivement côté serveur** (jamais côté client seul, pour éviter qu'un joueur puisse accéder à des informations qu'il ne devrait pas voir en inspectant le trafic réseau), selon un rayon de vision autour de chaque pion (voir « Rayon de vision » ci-dessous), bloqué par les murs et obstacles définis sur la carte.

Chaque case de la carte a l'un des trois états suivants :

1. **Jamais vue** : brouillard total.
2. **Déjà vue mais hors du champ de vision actuel** : case grisée, le contenu connu reste affiché mais pas son état présent.
3. **Actuellement visible** : pleine visibilité.

Cet historique des cases explorées est **partagé au niveau de la partie** et non propre à chaque joueur : une case découverte par un joueur reste grisée pour l'ensemble du groupe. Le MJ peut activer ou désactiver ce mécanisme d'historique pour sa partie ; désactivé, le brouillard redevient binaire (visible ou non, sans mémoire des zones explorées).

Le MJ ne subit aucun brouillard : il dispose d'une vision complète de la carte en permanence.

### Réalisation

- **[TRANCHÉ]** **Ce qui bloque la vue.** Seuls les murs (`wall`) bloquent la vue, comme ils sont seuls à bloquer le déplacement. Terrain, ville et bâtiment sont décoratifs et ne bloquent pas la vue.
- **Calcul serveur exclusif.** À chaque déplacement accepté d'un pion, à chaque arrivée ou départ d'un joueur sur le canal de la partie et à la publication de la carte, le serveur calcule le champ de vision de chaque pion dont le joueur est en ligne (`Fog::SymmetricShadowcasting`, rayon de `Rules::VisionRadius`), en fait l'union, puis diffuse l'état filtré. Le MJ et l'écran TV ne contribuent pas à la vision ; le pion d'un joueur hors ligne ne voit rien. Exception : pendant la [phase de placement](combat.md#phase-de-placement) d'un combat, un personnage qui combat voit depuis sa case de départ.
- **Historique.** Les cases déjà vues sont stockées dans `map_states.seen_cells`, un bitmap (un bit par case, `y × largeur + x`) propre à la partie. Il ne fait que croître : la mise à jour fusionne les cases visibles sous verrou de ligne (`PartyVision`), si bien que deux déplacements simultanés n'effacent jamais une case vue. Un changement de dimensions de la carte le remet à zéro.
- **[TRANCHÉ]** **Déplacement dans le brouillard.** Un joueur ne déplace son pion que vers une case actuellement visible (la vue commune, complétée par le champ de vision du pion déplacé). Toute autre case de la grille est refusée par une réponse unique (même statut, même message), identique quel que soit son contenu (mur, pion caché ou case libre), pour qu'aucune requête ne trahisse la carte cachée ; ce contrôle passe avant ceux du mur et de la case occupée. Une case hors de la grille garde son erreur propre (la taille de la grille n'est pas un secret). Le MJ n'a pas cette limite.
- **[TRANCHÉ]** **Case déjà vue modifiée par le MJ.** En V1, une case déjà vue affiche son type actuel, pas celui dont les joueurs se souviennent.
- **Carte filtrée (joueurs et TV).** `TableProjection.map_state` renvoie `{ width, height, cells, fog }` : `fog[y][x]` vaut `unseen`, `seen` ou `visible`, et `cells[y][x]` porte le type de la case sans exception sauf `nil` pour une case jamais vue (ni terrain, ni mur, ni point de départ). Les pions ne sont transmis que sur une case actuellement visible, à tous les niveaux de profondeur d'un message.
- **Affichage.** Une case jamais vue est un brouillard opaque, une case déjà vue est grisée, une case visible est nue ; les couleurs viennent des rôles `--c-fog-unseen` et `--c-fog-seen` de `tokens.css`, en clair et en sombre. Les trois états sont aussi donnés aux technologies d'assistance (description de la carte : nombre de cases par état).

## Rayon de vision

**[TRANCHÉ]** Le rayon de vision d'un personnage, en cases, est calculé par le serveur :

- **rayon de base : 4 cases** ;
- **+2 cases, une seule fois**, si le personnage possède une compétence « Vision », quelle qu'en soit l'origine
  (raciale, de métier ou bonus) — deux compétences « Vision » ne donnent pas +4. La compétence est reconnue par son
  nom, jamais par son identifiant en base ; la comparaison ignore la casse, les espaces de bord et les accents
  (« vision », « Vision » et «  VISION » comptent ; « Vision nocturne » ne compte pas) ;
- **+ la somme des bonus de vision de tous les objets équipés** : chaque objet de l'arsenal porte un bonus de vision
  réglé par le MJ, positif ou négatif (un malus est permis) — voir [`armes-et-inventaire.md`](armes-et-inventaire.md) ;
- **+ l'ajustement manuel du MJ** (voir ci-dessous) ;
- le résultat **ne descend jamais sous 1 case**.

Aucune caractéristique ne module le rayon de vision.

**[OBLIGATOIRE]** Le rayon de vision d'un personnage doit pouvoir être **ajusté manuellement par le MJ**, en plus du calcul automatique ci-dessus — un override du MJ au cas par cas (besoin narratif ponctuel, équipement temporaire, sort de vision, etc.), qui vient s'ajouter au calcul automatique sans le remplacer structurellement.

**[TRANCHÉ]** L'ajustement est un entier de −10 à +10 par personnage (`characters.vision_adjustment`, 0 par défaut, borné aussi par une contrainte CHECK en base), additionné au rayon automatique avant le plancher de 1 case : `max(1, 4 + compétence + objets + ajustement)`. Le MJ le règle dans l'onglet Carte, panneau « Partie », avec deux boutons − et + par personnage et le détail du rayon (base, compétence, objets, ajustement, total) ; la requête est `PATCH /parties/:party_id/characters/:id/vision_adjustment` (MJ seul, CSRF, personnage de la partie de l'URL), qui recalcule et diffuse le brouillard d'une carte publiée. L'ajustement et le détail du rayon ne sortent que vers le MJ : jamais côté joueurs ni côté TV.

**[TRANCHÉ]** La mémoire du brouillard s'active ou se coupe par un interrupteur du même panneau (`map_states.fog_memory`, activée par défaut ; `PATCH /parties/:party_id/map/fog_memory`, MJ seul, CSRF). Coupée, le brouillard est binaire : aucune case n'est « déjà vue » ni ne porte de type hors de la vue actuelle, pour les joueurs comme pour la TV, et l'historique `seen_cells` n'est ni lu ni enrichi — il reste tel quel et réapparaît à la réactivation (seules les cases vues pendant que la mémoire était active).

## État « actuellement visible » : une vue unifiée

**[TRANCHÉ]** L'état « actuellement visible » (voir ci-dessus) n'est **pas personnalisé par joueur**. C'est une **union** : la vision de tous les personnages joueurs connectés à un instant T est fusionnée en un seul état partagé. Si un joueur voit une case à l'autre bout de la carte alors qu'un autre est ailleurs, cette case est « actuellement visible » pour tout le monde, pas seulement pour le personnage qui la voit effectivement.

Conséquence pratique : chaque écran joueur et l'écran TV appliquent **exactement la même logique de calcul** de brouillard — il n'y a pas de règle d'affichage spécifique à la vue TV (voir [`vue-tv.md`](vue-tv.md)), elle hérite directement de cette vue unifiée.

**[TRANCHÉ]** La liste des **PNJ rencontrés** suit la même règle collective : c'est **une liste commune à toute la
partie**. Un PNJ révélé par la vision unifiée entre dans la liste de tous les joueurs, pas seulement de celui dont le
personnage l'a effectivement vu.

## Vue MJ, Joueur et TV

| Élément | MJ | Joueur | Vue TV |
|---|---|---|---|
| Carte (positions, brouillard) | Vision complète, sans brouillard | Brouillard 3 états, historique partagé de la Party | Identique à la vue joueurs (brouillard cumulé) |
| Fiches personnage | Accès à toutes les fiches de la partie | Accès à sa propre fiche | Non affichées |
| PV et états de personnage (Blessé, Critique, À terre) | Visibles | Visibles | **Jamais affichés** ; en combat, l'ordre d'initiative s'affiche, noms seulement |
| Pitch de la partie | Brouillon et version publiée | **Version publiée seule**, rien tant que le MJ n'a pas publié | Non affiché |
| Bible narrative de l'univers | Accès complet | Lecture seule ; **chapitres révélables un à un par le MJ** | Non affichée |
| Référentiel d'univers | Édition complète | Lecture seule (création de fiche) | Non affiché |
| Historique des lancers de dés | Visible pour toute la partie | Visible pour toute la partie | **Bandeau d'historique groupé, en grands caractères** |

Voir [`vue-tv.md`](vue-tv.md) pour le détail de l'affichage collectif.
