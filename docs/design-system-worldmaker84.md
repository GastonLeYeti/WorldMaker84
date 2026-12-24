# Design system WorldMaker84 — « Newhope »

> Document de référence de l'interface. Les planches du dossier de maquettes décrivent les écrans ; en cas de
> divergence, ce document et [`parcours-et-ecrans.md`](parcours-et-ecrans.md) font foi.
>
> Compléments : [`parcours-et-ecrans.md`](parcours-et-ecrans.md) pour l'inventaire des écrans et la navigation,
> [`planning-et-seances.md`](planning-et-seances.md) pour la fonctionnalité de séances.

## 1. Direction

**Profondeur.** Un plan est d'autant plus proche du joueur qu'il flotte plus haut au-dessus de la scène : la scène
(la carte, le fond de page) ne bouge jamais, les plans de verre se posent devant elle et projettent une ombre
d'autant plus longue qu'ils sont élevés. Une lumière unique vient d'en haut à gauche et accroche l'arête de chaque plan.

Principes :

- **Une scène, des plans.** Le niveau 0 (e0) est la scène. Les niveaux e1 (barre de partie, légende, zoom),
  e2 (panneaux, cartes) et e3 (dés, fenêtres modales) sont des plans de verre : fond translucide, flou de ce qui est
  derrière, liseré lumineux sur l'arête haute et gauche, ombre portée.
- **Deux thèmes complets**, clair et sombre. Le thème suit `prefers-color-scheme` ; `data-theme="light"` ou
  `data-theme="dark"` sur `<html>` en force un. Le compte choisit dans son Profil entre Système (aucun attribut,
  l'appareil décide), Clair et Sombre ; seul le layout applicatif des pages connectées pose l'attribut, jamais
  l'écran TV ni les pages sans session.
- **Une seule couleur d'accent** (magenta) pour l'action, et le **secret** en bleu lune, toujours en pointillé. **[TRANCHÉ]**
  Les teintes d'onglet et de rareté désignent une catégorie, pas une action : elles ne concurrencent pas l'accent.
- **Une seule famille de caractères** (Parkinsans), des chiffres alignés partout.
- **Le client affiche, le serveur décide** : aucun composant ne recalcule une règle de jeu.
- **Le téléphone n'est pas une cible** : le plus petit gabarit est la tablette 1024 × 768.

## 2. Tokens

Deux niveaux, déclarés une seule fois dans `app/assets/stylesheets/tokens.css` (le seul fichier où une couleur est
écrite). Chaque primitive est écrite `light-dark(clair, sombre)` : le schéma de couleur du document choisit.

### Niveau 1 : primitives

Graphite, onze pas rangés par distance à la scène (g0 = la scène, g10 = l'encre) :

| Pas | Clair | Sombre |
|---|---|---|
| g0 scène | `#E3E7EE` | `#0E1117` |
| g1 | `#FAFBFC` | `#171B23` |
| g2 | `#F0F2F6` | `#1E232D` |
| g3 | `#DDE1E8` | `#283040` |
| g4 | `#C6CCD6` | `#363E4E` |
| g5 | `#A2AAB7` | `#4B5466` |
| g6 | `#737C8C` | `#717B8E` |
| g7 | `#4F5767` | `#A3ACBB` |
| g8 | `#3B4250` | `#BCC3CF` |
| g9 | `#252A34` | `#DCE0E7` |
| g10 encre | `#11141A` | `#F3F5F8` |

Teintes : accent `#A0106F` (clair) / `#F46CCB` (sombre), texte sur accent `#FFFFFF` / `#1C0618`, succès `#0A6B49` / `#4CD69E`,
alerte `#7A4C00` / `#F4BA4E`, danger `#AE2F0C` / `#FF8A63`, lune (secret) `#2D5591` / `#9DB4E2`.
**[TRANCHÉ]** Teintes d'onglet et de rareté : une teinte par onglet de la barre de partie et une par rareté
(commun, peu commun, rare, épique, légendaire), toutes définies dans `tokens.css`, en clair et en sombre, avec les mêmes
planchers de contraste que les autres teintes (élément ≥ 3:1, texte ≥ 4,5:1). Chaque valeur ci-dessous atteint 4,5:1 sur
la scène, le plan et sa propre teinte à 16 %, dans les deux thèmes :

| Token | Clair | Sombre |
|---|---|---|
| `--tab-combat` | `#9F2F25` | `#E0857D` |
| `--tab-npc` | `#7E4E1E` | `#D48F49` |
| `--tab-weapons` | `#635917` | `#CFB930` |
| `--tab-bible` | `#3E6117` | `#85CF30` |
| `--tab-map` | `#186532` | `#30CF65` |
| `--tab-sheets` | `#17635D` | `#30CFC1` |
| `--tab-party` | `#205D88` | `#5EA6D9` |
| `--tab-universe` | `#3E30CF` | `#9C96E6` |
| `--tab-dice` | `#7D2BB8` | `#BE89E3` |
| `--rarity-common` | `#525968` | `#98A0AE` |
| `--rarity-uncommon` | `#186532` | `#30CF65` |
| `--rarity-rare` | `#1C599E` | `#69A3E5` |
| `--rarity-epic` | `#8329B0` | `#C487E3` |
| `--rarity-legendary` | `#78500A` | `#EC9C13` |

**Teintes de dé.** Huit teintes nommées que le joueur choisit pour ses dés, toutes dans `tokens.css`, en clair et en sombre ;
l'accent (`--dice-accent`) reprend `--p-accent`. Le chiffre gravé garde au moins 4,5:1 sur chaque finition (mat, verre,
métal, nacré), avec l'encre claire ou sombre de la scène :

| Token | Clair | Sombre |
|---|---|---|
| `--dice-graphite` | `#3A4252` | `#485268` |
| `--dice-ivory` | `#E9E2D0` | `#E4DCC6` |
| `--dice-forest` | `#2F7A52` | `#35A06A` |
| `--dice-midnight` | `#22366B` | `#324C94` |
| `--dice-blood` | `#9E1F2A` | `#A02B38` |
| `--dice-amber` | `#D08A22` | `#E5A83A` |
| `--dice-violet` | `#5B3E9A` | `#6F52BA` |

Lumière et verre : ombre `rgb(28 34 58 / 0.55)` / `rgb(0 0 0 / 1)`, liseré `rgb(255 255 255 / 0.95)` / `rgb(255 255 255 / 0.16)`.

Lumière de la carte (la nuit, rien n'éclaire le sol hormis les torches) : ambiance `rgb(195 205 224 / 1)` / `rgb(126 147 198 / 0.52)`,
cœur de torche `#FFFFFF` / `#FFF4E4`, bord de torche `#FFFFFF` / `#B07E52`, vide `#2A2F39` / `#050608`, grille `rgb(20 16 10 / 0.16)` / `rgb(20 16 10 / 0.2)`.

Brouillard de guerre : case déjà vue `rgb(74 82 98 / 0.55)` / `rgb(132 140 158 / 0.62)` (voile gris-bleu : la case est nettement grisée, y compris en sombre, et se distingue du terrain et de la case visible ; le sol reste lisible), case jamais vue `#8D96A6` / `#2B3340` (nuage opaque et doux, aucun terrain, jamais noir ; plus clair que le voile en thème clair, plus sombre en thème sombre, donc toujours distinct de la case déjà vue), bouffées du nuage `#B4BBC7` / `#3E4859` (ton clair) et `#767F90` / `#1F2530` (ton sombre).

Matières de la carte, identiques dans les deux thèmes (seule la lumière change) : herbe `#6A8A4C`, brin `#87A660`, sous-bois `#465F37`,
eau `#3A6A84`, ondulation `#B9D7E4`, rive `#C9BD98`, route `#A89A80`, bois `#7C6249`, terre `#8E7A60`, pierre claire `#A3A098`,
pierre sombre `#5B5853`, roche claire `#CFCBC2`, roche sombre `#6B675F`, cendre `#4A4642`.

### Niveau 2 : rôles

Quatorze rôles, plus quatre rôles de brouillard lus par le canvas de la carte ; les composants ne lisent que ceux-ci. « Déjà vue » est un voile translucide qui laisse lire le terrain (`--c-fog-seen`, primitive `--p-fog-seen`). « Jamais vue » est un nuage opaque et doux, jamais noir : gris-bleu pâle en clair (`#8D96A6`), brume gris-bleu sombre en sombre (`#2B3340`) (`--c-fog-unseen`, primitive `--p-fog-unseen`), avec deux tons de bouffées statiques (`--c-fog-cloud-lit` et `--c-fog-cloud-shade`, primitives `--p-fog-cloud-lit` et `--p-fog-cloud-shade`). Les bords du nuage face à une case vue ou visible s'estompent sur environ 0,4 case, sans masquer la case ; la texture est statique et ne dépend que des états de brouillard déjà fournis par le serveur.

| Rôle | Primitive | Usage |
|---|---|---|
| `--c-scene` | g0 | fond de page, la scène |
| `--c-plane` | g1 | surface d'un plan, texte posé sur l'encre |
| `--c-well` | g0 à 72 % | creux (champ, piste, segmented) |
| `--c-line` | g4 | filet, séparateur |
| `--c-ink` | g10 | texte principal |
| `--c-ink-soft` | g7 | texte secondaire, plancher de contraste : ≥ 4,5:1 sur la scène et sur chaque plan, dans les deux thèmes |
| `--c-accent` / `--c-on-accent` | accent | action principale, sélection, focus |
| `--c-secret` | lune | ce que seul le MJ voit, **toujours en pointillé** |
| `--c-success` / `--c-warning` / `--c-danger` | teintes | états, séparés de l'accent |
| `--c-shadow` | ombre | ombre portée |
| `--c-rim` | liseré | arête éclairée d'un plan |

**Grammaire de l'accent.** Il signifie « ici, l'action » : le bouton principal, l'élément sélectionné, le focus,
la valeur qui change. Il ne signifie jamais un état (succès, alerte, erreur), ni une catégorie, ni le secret. Les
seules couleurs de catégorie admises sont les teintes d'onglet et les teintes de rareté, jamais une couleur par univers
d'origine.

### Élévation, typographie, espace, forme, mouvement

- **Plans** : `e1` (flou 14, fond à 85 %), `e2` (flou 28, 88 %), `e3` (flou 44, 94 %), avec `--e1-shadow` à `--e3-shadow`. Sans
  `backdrop-filter`, le fond devient opaque et rien d'autre ne change.
- **Typographie** : `--t1` 13, `--t2` 15, `--t3` 18, `--t4` 24, `--t5` 36, `--t6` 64 px.
- **Espacement** : `--s1` à `--s8` = 4, 8, 12, 16, 24, 32, 48, 64 px.
- **Rayons** : `--r1` 8, `--r2` 16, `--r3` pilule.
- **Cible tactile** : `--size-control` 44 px.
- **Mouvement** : deux durées, `--d1` 160 ms et `--d2` 420 ms, une courbe `--ease` ; tout est supprimé sous `prefers-reduced-motion`.

## 3. Typographie

Parkinsans, auto-hébergée (licence SIL OFL, `app/assets/fonts/LICENSE-parkinsans.txt`), un seul fichier variable
(400 à 700, sous-ensemble latin). Une seule famille suffit à la hiérarchie, qui passe par la taille et la graisse. Chiffres tabulaires partout (`tabular-nums`).

## 4. Composants

### Socle

- **Bouton** : 44 px, rayon `--r1`. Primaire = accent plein ; secondaire = contour `--c-ink-soft` ; discret = texte doux ;
  danger = contour danger. Désactivé = contour pointillé et texte doux (jamais l'opacité seule).
- **Icône seule** : 44 × 44, `aria-label` obligatoire.
- **Plan / carte** (`ds-card`, `ds-plane`) : verre e2 par défaut, `ds-e1` / `ds-e3` pour changer de hauteur. Sélection : anneau accent de 2 px.
- **Champ** : 44 px, fond creux, contour `--c-ink-soft` (3:1), ombre interne, `<label>` 13 px au-dessus ; focus = anneau accent. Champ multiligne : `FieldComponent` avec `multiline: true` (classe `ds-field__input--multiline`).
- **Segmented** : piste en creux, la pastille est un plan surélevé qui glisse (`transform`, `--d2`) ; sans animation au premier rendu ni sous `prefers-reduced-motion` ; les boutons restent des `aria-pressed`. Avec `field:`, chaque bouton est un `submit` portant le champ et sa valeur (réglage du thème du Profil), sans JavaScript.
- **Interrupteur** : piste 38 × 22 (accent si actif), `<label for>` + `<input type="checkbox">` masqué.
- **Chip, badge de statut, avatar** : tons nommés par rôle (`accent`, `success`, `danger`), teinte d'état à 14 %, texte dans la teinte ; le mot porte le sens, la couleur le renforce. Le **secret** est un badge en pointillé bleu lune.
- **Onglets** **[TRANCHÉ]** : chaque onglet de la barre de partie a sa teinte propre, en clair et en sombre (contraste de
  l'élément ≥ 3:1, texte ≥ 4,5:1). L'onglet courant se lit **à la fois** par sa teinte et par sa hauteur (plan surélevé) ;
  libellés toujours visibles. La teinte est une catégorie, pas une action.
- **Rareté** **[TRANCHÉ]** : échelle commun / peu commun / rare / épique / légendaire, une teinte par rareté. La teinte n'est
  jamais seule : le mot et une icône portent toujours le sens. C'est une exception explicite à « pas de couleur par
  catégorie ».
- **Pions** : forme et initiale, jamais la seule couleur (disque = joueur, losange = PNJ, hexagone = hostile, pointillé = hors ligne).
- **Popup** : `<dialog>` modal natif en plan e3, focus piégé, Échap la ferme, le focus revient au déclencheur.
- **Message flash** : information = teinte accent, alerte = teinte danger, `role="status"` / `role="alert"`.
- **Ligne de liste** : 56 px, séparateur `inset 0 -1px 0`. Les filets sont des `box-shadow` inset, jamais des `border`.
- **Carte de partie** (`PartyCardComponent`) : plan e2 en lien vers l'onglet Partie selon le rôle, hauteur fixe, vignette de monde en tête (`VignetteComponent`) portant l'initiale décorative du dernier mot du nom (article élidé ignoré), nom, ligne serveur, statut en mots.
- **Scène et voile** (`ds-scene`, `ds-veil`, `scene.css`) : le monde vu du dessus, fait des seuls matériaux de carte (`--m-*`) et de la lumière de carte (`--l-*`), posé derrière toutes les pages connectées sous un voile qui laisse les plans de verre se lire (voile à 88 % : texte secondaire nu ≥ 4,5:1 dans les deux thèmes). Six mondes (`ds-world--0` à `5`) partagés par la scène et les vignettes ; la création de partie met le monde choisi en scène avec un voile mince, tout son texte étant sur des plans.
- **Vignette** (`VignetteComponent`, `ds-vignette`) : aperçu décoratif et masqué aux technologies d'assistance d'un monde (graine = identifiant de la partie ou de l'univers), en attendant une vraie miniature de carte servie par le serveur.
- **Tuile de choix** (`ChoiceTileComponent`, `ds-choice`) : bouton natif `aria-pressed` pour un choix exclusif (univers, race ou métier, compétence). Variantes de mise en page : `row` (une ligne), `card` (carte avec badge et détails), `media` (vignette à côté ou au-dessus ; l'univers vierge est en pointillé). Choisie : anneau accent de 2 px et pastille de coche ; désactivée : texte barré et raison écrite.
- **Badge secret** (`SecretBadgeComponent`) : ce que seul le MJ voit. Bleu lune `--c-secret`, toujours en pointillé, œil barré et mot « Secret » ; nom accessible « Secret, visible du MJ seulement ». Composant à part et non un ton de badge de statut : le secret est une règle de visibilité, ni un état ni une catégorie. Le serveur décide de le rendre ; une page de joueur n'en contient jamais.
- **Badge de rareté** (`RarityBadgeComponent`) : commun, peu commun, rare, épique, légendaire. Une teinte par niveau (`--rarity-*`, deux thèmes), toujours accompagnée du mot et d'un pictogramme de forme distincte.
- **Confirmation d'une action définitive** (`ConfirmPopupComponent`) : bouton danger et popup e3, un seul composant pour annuler, supprimer et fermer une partie (textes sous `parties.<action>`). Variantes : liste de conséquences et saisie du nom de la partie (fermeture). Le serveur décide, la popup affiche son refus dans une région `role="alert"`.
- **Chip et badge de statut** : vocabulaire de tons commun (`neutral`, `accent`, `success`, `warning`, `danger`). Chip = catégorie ou étiquette ; badge de statut = état.
- **HUD de la partie** (`MapHud.jsx`) : la carte plein cadre est la scène ; trois plans de verre la survolent. En bas à gauche, mode de jeu (Exploration choisi, Combat désactivé avec sa raison écrite), vision (état neutre tant que le serveur n'envoie pas le brouillard) et publication (MJ) ; à droite, les pions ; en bas à droite, légende des cases et zoom d'affichage (réglage local du navigateur, aucune donnée).
- **Panneau d'accès** (`AccessPanelComponent`) : visuel décoratif de carte à gauche, carte d'accès à droite (onglets Se connecter / Créer un compte).
- **Aperçu d'e-mail** et **fiche** : posés sur des plans, aucun papier distinct.

### Barre de partie

`PartyBarComponent`, plan e1 persistant en haut de chaque page d'une partie : retour vers « Parties », nom de la partie avec son
statut en seconde ligne, onglets selon le rôle (groupe « Jouer », puis « Préparer » pour le MJ, séparés par un filet), et à droite
« Écran de jeu » (MJ). Le Combat est un mode de la Carte et les Dés une action globale, pas des onglets de plus.
**[TRANCHÉ]** La barre ne se replie jamais : sur la carte en plein écran, elle reste un plan e1.

### Fiche, inventaire, référentiels

Composants des fiches, de l'inventaire et des onglets « Préparer » (catalogue Lookbook : « Library sheet »). Le serveur
fournit chaque chiffre et chaque état ; aucun composant ne calcule une règle.

- **États vide, chargement, erreur** **[TRANCHÉ]** (`EmptyStateComponent`, `LoadingStateComponent`, `ErrorStateComponent`), posés sur un plan e2.
  Vide : une phrase et l'action suivante (en emplacement). Chargement : un squelette qui a la forme du contenu à venir, jamais un
  spinner seul (région `role="status"` en `aria-busy`, pulsation coupée sous `prefers-reduced-motion`). Erreur : un message, l'action
  « Réessayer » et `role="alert"`.
- **Barre de progression** (`ProgressBarComponent`) : `role="progressbar"` nommé (« Points de vie : 12 sur 20 »). L'état (normal, blessé,
  critique, à terre) est calculé par le serveur ; la teinte (succès, alerte, danger) ne fait que le renforcer, le mot est écrit à côté.
- **Tuile de chiffre** (`StatTileComponent`) et **fiche vitale** (`VitalsCardComponent` : PV et barre, défense, initiative `d20 + Dextérité`, état en mots).
- **Tuile de caractéristique en lecture seule** (`CharacteristicTileComponent` sans allocation) : total, modificateur et décomposition Base · Race · Métier · Points ; badge secret pour la fiche vue par le MJ.
- **Ligne de compétence** (`SkillRowComponent`) : badge d'origine Raciale / Métier / Bonus ; dans le pool en lecture seule, qui l'a prise ou « Aucune fiche ». **Badge du pool** (`ReadOnlyPoolBadgeComponent`) : « Pool commun · lecture seule ».
- **Badge de restriction** (`RestrictionBadgeComponent`) : « Libre », les noms (deux au plus), un décompte ou « Races · Métiers ». Le nom accessible commence par le texte visible, puis énonce la règle complète, en OU : remplir l'une des deux conditions suffit.
- **Ligne d'objet** (`InventoryItemRowComponent`) : équipé ou dans le sac, sans emplacement, poids ni niveau. « Équiper » est remplacé par le motif écrit quand la restriction l'interdit (décision du serveur). **Statut du porteur** (`BearerStatusComponent`) : simple signalement, sans conséquence automatique.
- **Fiches de la partie** (`SheetBrowserComponent` = `SheetListComponent` + `SheetCarouselComponent`) : liste compacte par défaut, pour surveiller les PV ; bascule vers le carrousel mémorisée localement par navigateur (`localStorage`, aucune donnée serveur).
- **Tableau de référentiel** (`ReferentialTableComponent`) : colonnes triables (liens, `aria-sort`), modificateurs en chips, usage, éditeur de l'entrée sélectionnée sous la liste. **Suppression bloquée** (`BlockedDeletionComponent`) : bouton éteint et motif écrit ; l'usage compté est celui de la partie courante, jamais un décompte de la plateforme.
- **Éditeur de modificateurs** (`ModifierEditorComponent`) : six champs distincts, erreurs par champ, et l'avertissement « N fiches seront recalculées » avant l'enregistrement d'une entrée déjà utilisée.
- **Groupe de doublons** (`DuplicateGroupComponent`) : « Fusionnés » ou « Conservés côte à côte » ; le badge d'origine distingue les copies, et le MJ peut renommer une copie dans l'univers de la partie.
- **Carte de créature** (`CreatureCardComponent`), **PNJ rencontrés** (`NpcMetListComponent`, liste collective et note personnelle) et **lecteur de la bible** (`BibleReaderComponent` : chapitre verrouillé = « Chapitre N · verrouillé » et cadenas, sans titre ni texte (le serveur n'envoie jamais le titre d'un chapitre non révélé) ; mention « Texte généré à partir du Pitch, relu par le MJ »).

### Table et combat

Composants React de l'île (`app/frontend/components/combat/`), catalogués dans Lookbook (rubrique « Île React »). Ils n'affichent que ce que le serveur calcule : ordre, tour courant, égalités, PV et états, distances, portée, rayon de vision.

- **Ordre d'initiative** (`InitiativeOrder`) : plan e2, round en chip, une ligne de 56 px par participant (pion, nom, total). Le tour courant porte l'anneau accent de 2 px et un nom accessible « Tour en cours » (`aria-current="step"`). Une égalité parfaite est signalée par un chip « Égalité » ; le MJ la départage avec deux boutons d'icône nommés (« Passer X avant / après »). La barre de PV (`<meter>`, valeur chiffrée et état écrit : Blessé, Critique, À terre) n'existe que côté MJ. `size="tv"` : caractères ≥ 24 px, noms seulement, aucun PV ni contrôle.
- **Économie d'actions** (`ActionEconomy`) : Action, Action bonus, Réaction ; disponible (contour plein et coche) ou utilisée (pointillé et libellé barré), toujours avec le mot.
- **Déplacement** (`MovementMeter`) : « 2 / 6 cases » sur un `<meter>` ; le total vient du serveur ; épuisé = chip « Déplacement épuisé ».
- **Cible** (`TargetCard`) : pion, nom, chip « Ciblée » ou « Zone », distance en cases, chip « Hors de vue » si la case n'est pas visible, badge secret pour une cible cachée aux joueurs.
- **Choix d'action** (`ActionPicker`) : une tuile par arme (nom, type de portée, portée, formule `1d20 + n`). Indisponible = désactivée en pointillé avec la raison écrite (« Aucune cible à portée »).
- **Mode de jeu** (`CombatModeToggle`) : `Segmented` Exploration / Combat, partagé avec `MapHud`. Combat désactivé tant que le serveur ne l'autorise pas, raison écrite sous le contrôle.
- **Rayon de vision** (`VisionRadiusStepper`) : pas de 1 case, minimum 1, chip « Forcé par le MJ » avec le rayon calculé écrit à côté.
- **Légende du brouillard** (`FogLegend`) : visible, déjà vu, jamais vu ; le MJ n'a pas de brouillard et la légende le dit.
- **Barre d'outils de l'éditeur de carte** (`MapEditorToolbar`) : terrain, mur, ville, bâtiment, départ, gomme (`aria-pressed`, icône et mot), annuler et rétablir.
- **Combat tactique sur la carte** (`CombatBoard`, `AttackPanel`, `zones/`) : chaque état d'une case a son dessin, jamais la couleur seule. Case accessible = tuile claire à point central ; portée = contour ; hors de portée = hachures ; case visée = équerres ; case touchée = tuile pleine cernée ; cible possible = pointe de flèche ; pion touché = éclat. La visée suit la souris, un clic, un toucher ou une flèche du clavier la fixe. Pendant la visée, la légende du terrain laisse sa hauteur au panneau d'attaque.
- **Visée d'un joueur** (`ShownAimPanel`, MJ seul) : badge secret, arme, dégâts, pions touchés ; « PV » choisit le participant dans le panneau Combat. Elle disparaît au changement de tour.
- **Zoom de la carte** (`MapZoomControl`) : de 50 % à 200 %, réglage local du navigateur, partagé avec `MapHud`.
- **Indicateur de reconnexion** (`ReconnectIndicator`) : « Reconnexion… » discret (`role="status"`), affiché seulement après une seconde sans connexion ; la rotation de son icône est coupée sous `prefers-reduced-motion`.

### TV et présence

Composants de l'écran TV (React, île `tv_screen`) et de la présence, catalogués dans Lookbook (« Île React / TV et présence », et `TvPresenceComponentsPreview` pour les composants serveur), dans les deux thèmes. Aucune variante locale : uniquement les tokens `--c-*` et les composants existants.

- **Écran TV** : lecture stricte, sans aucun contrôle, texte d'au moins 24 px (`--t4`). `TvHeader` (nom de la partie, mode Combat ou Exploration écrit), `TvInitiativeBand` (`InitiativeOrder size="tv"` : noms et ordre seulement, jamais de PV ni d'état, même si le serveur en envoyait), `TvRollBand` (`RollHistory size="tv"` : le total, jamais la Défense ni le verdict), `TvExpiryBanner` (« Fin du mode TV dans 1 h » dans une région `role="status"` toujours présente ; lien introuvable ou expiré, sans trace de la partie).
- **Lien TV du MJ** : variantes Lookbook de `TvModeBlock` (actif, expire bientôt, coupé, copié), pilotées par ses vrais boutons sur un serveur factice.
- **Présence** (`PresenceStackComponent`, barre de partie) : un pion par joueur (`PawnComponent`, forme et initiale), plein si connecté, en pointillé si hors ligne, avec l'état écrit pour les aides techniques. « TV connectée » n'apparaît que pour le MJ. La présence vient du serveur ; le composant n'en calcule rien.
- **Réponse à une séance** (`PresenceResponse`) : Oui, Non, Peut-être en `aria-pressed` (`Segmented`) et décompte écrit des réponses de la partie ; aucune relance du MJ.
- **Génération** (`GenerationProgressComponent`) : une ligne par lot (bible, carte, peuplement), statut écrit (En cours, Terminé, Échec) et bouton « Relancer » nommé par le lot, seulement sur un lot en échec. Vide, chargement et erreur reprennent les composants d'états communs.
- **À faire du tableau de bord** (`DashboardTodoComponent`) : invitations en attente, « Créer votre fiche » par partie rejointe sans fiche, « Répondre à la séance » par séance proposée sans réponse et, pour le MJ, génération en échec à « Relancer » ; état vide commun.

### Dés

Composants React de `app/frontend/components/dice/`, aperçus dans Lookbook (« Île React / Dés ») dans les deux thèmes. Le serveur tire les valeurs, désigne les dés écartés, calcule le total, le critique et le verdict ; le client affiche.

- **Teintes de dé** : huit tokens `--dice-*` (accent par défaut, graphite, ivoire, vert forêt, bleu nuit, rouge sang, ambre, violet), en clair et en sombre. Le chiffre gravé prend l'encre au meilleur contraste (≥ 4,5:1 sur chaque finition, vérifié par test). Finitions : mat, verre, métal, nacré. Une teinte n'est jamais seule : son nom et la finition sont écrits.
- **Table 3D** (`DiceTray3D`) : canvas WebGL (three.js) et physique (cannon-es) rejouée depuis une graine, simulée dans un Web Worker. Le dé est réétiqueté par une symétrie pour que la face du haut porte la valeur du serveur ; la valeur s'affiche au-dessus du dé et le repos s'atteint par un lissage de 0,6 s. three.js est importé à l'ouverture de la popup seulement. Sans WebGL, les valeurs s'affichent en 2D ; sous `prefers-reduced-motion`, le résultat s'affiche directement.
- **Composition** (`DiceComposer`) : compteurs d4 à d20, 10 dés au plus, second jet d'un avantage compris, formule affichée. **Avantage** (`AdvantageSelector`) : Normal, Avantage ou Désavantage ; « Appliquer à » (un dé du type choisi est lancé deux fois) est masqué en Normal et désactive les types sans dé. **Modificateur** (`RollModifier`) : pas signé.
- **Résultat** (`RollReadout`) : total, formule avec le dé écarté barré, « Réussite critique » ou « Échec critique » sur le d20 conservé ; « Touché » ou « Raté » seulement si la Défense est fournie. **Saisie physique** (`PhysicalRollEntry`) : une valeur par dé, plus de 10 dés refusés.
- **Historique** (`RollHistory`, `size="tv"` pour les grands caractères), **clé des dés** (`PlayerDiceKey`), **son** (`SoundToggle`, coupé par défaut, préférence du navigateur), **apparence** (`DiceStyleEditor` : 8 couleurs, 4 finitions, aperçu d20 ; données statiques, la préférence serveur viendra plus tard).
- **Fenêtre** (`DicePopup`) : assemble le tout dans la `<dialog>` modale e3 (focus piégé, Échap).

## 5. Mise en page

| Contexte | Gabarit | Gouttière |
|---|---|---|
| Pages hors partie (accès, tableau de bord, création, planning, profil) | 1440 × 900, colonne max 1120 ; tableau de bord et création : 1320 en deux colonnes (contenu · colonne latérale de 360 px) | `--s4` à `--s7` |
| Page de partie | barre de partie e1 puis contenu, colonne max 1280 | `--s4` |
| Tablette (plus petit gabarit) | 1024 × 768 | `--s4` |
| Écran de jeu (TV) | 1280 × 720, aucun contrôle, texte ≥ 24 px, lisible à 3 m | centré |

En-tête de page : eyebrow, titre, sous-titre à gauche, actions à droite. Grilles `gap: var(--s5)`. Les pages hors partie
partagent un en-tête commun (plan e1) : marque, navigation (Parties · Planning), identifiant, déconnexion.

## 6. Navigation

Univers → Partie → Séance. Barre de partie persistante avec retour vers « Parties » ; onglets à libellés visibles ;
Combat comme mode de la Carte ; Dés comme action globale ; vocabulaire « Partie » et « Séance ». Détail dans
[`parcours-et-ecrans.md`](parcours-et-ecrans.md).

## 7. Arbitrages de conception

1. **« Lancer la génération » ouvre l'onglet Partie, pas la carte.** La `Party` existe dès la soumission au statut
   « en génération » (flux 4 du cahier des charges) ; l'onglet Partie est le seul endroit qui montre la progression par lot
   et qui porte la relance en cas d'échec.
2. **La carte se crée en trois temps** : génération paramétrée (ou grille vide), puis éditeur, puis publication explicite. **[TRANCHÉ]**
3. **Une invitation acceptée mène à la création de fiche**, pas directement à la partie.
4. **Brouillard collectif, rencontres collectives.** **[TRANCHÉ]** La vision est unifiée (union des joueurs connectés) et
   la liste des PNJ rencontrés est commune à toute la partie.
5. **Suppression bloquée rendue visible** : bouton éteint et motif écrit, plutôt qu'une erreur au clic.
6. **Mode TV par un lien secret, propre à la partie**, ouvert depuis l'onglet Partie du MJ (plus de code d'appairage) — voir [`vue-tv.md`](vue-tv.md).
7. **Le composant Dés est une popup**, jamais une page ; l'historique vit dans l'onglet Dés.
8. **L'onglet Combat est désactivé, pas masqué**, hors mode combat.
9. **Le planning est une page à part, pas un onglet de partie**, parce qu'il agrège plusieurs parties : il ne peut
   pas vivre dans le shell d'une partie donnée.
10. **Le MJ propose, les joueurs répondent** — pas de sondage multi-dates. L'interface reflète cette asymétrie :
    boutons de réponse côté joueur, décompte des réponses côté MJ (qui ne reçoit pas de relance).
11. **La création de fiche est une seule planche à état partagé**, pas quatre écrans séparés : les choix de race et
    de métier conditionnent la répartition et l'exclusion du pool. Une planche de documentation montre les
    quatre étapes côte à côte en réutilisant l'écran lui-même.
12. **Pas de couleur par univers d'origine.** **[TRANCHÉ]** Le système réserve la couleur à l'accent, aux statuts, aux
    onglets et aux raretés ; huit couleurs d'univers l'auraient fait exploser. L'origine se lit par un monogramme.
13. **Un doublon dit toujours ce qui a été créé** : une entrée s'il est fusionné (contenu identique), une entrée par
    version, **sous le même nom, sans suffixe**, s'il est conservé côte à côte (contenu différent) — les badges
    d'origine les distinguent, côté joueur comme côté MJ. **[TRANCHÉ]**
14. **Une restriction d'objet se lit en OU** — race autorisée ou métier autorisé, **[TRANCHÉ]** — et **est résumée
    dans la liste, détaillée à l'édition** ; le résumé ne remplace jamais la règle complète, portée par le nom
    accessible. Un porteur qui ne remplit plus la restriction est **signalé**, sans conséquence automatique : le MJ
    décide. **[TRANCHÉ]**
15. **Le pool global se montre, il ne s'édite pas depuis un univers.** **[TRANCHÉ]** Un MJ ne peut pas modifier une
    liste partagée par toutes les parties ; l'écran l'annonce par un badge « lecture seule » plutôt que par des
    boutons éteints. Seul l'usage **dans la partie courante** est affiché, jamais un décompte plateforme — le pool
    est figé en V1, éditable par personne.
16. **La bible se lit à deux niveaux** : le livret d'univers côté joueur (onglet Bible, chapitres révélés par le MJ)
    et le guide du MJ, qui n'apparaît sur aucun écran joueur. La carte de génération de l'onglet Partie annonce les
    deux.
17. **Une valeur non spécifiée n'est pas inventée.** **[TRANCHÉ]** Pas de niveaux, de poids ni d'emplacements fixes en
    V1 (les niveaux sont **[DIFFÉRÉ]** en V2) ; PV, défense et base 10 suivent les formules de
    [`fiche-personnage.md`](fiche-personnage.md).

## 8. Données de référence des maquettes

Compte : **Gaston** `#GAN-1234` (format : 2 premières lettres du pseudo + dernière lettre + 4 chiffres, figé à l'inscription).
Parties menées : *Les Cendres de Valmorne* (prête, 5/10, TV appairée, code `7QR2`, séance le samedi 26 septembre),
*Sous les Racines d'Ombrelieu* (en génération), *Le Pacte du Sel* (échec).
Parties jouées : *La Marche des Neuf Portes* (MJ Ambre `#AME-5678`, personnage Tamsin, Humaine rôdeuse, séance le mardi 22 septembre),
*Le Chant des Carrières* (MJ Rhoswen `#RHN-9012`, fiche à créer, séance le mercredi 30 septembre).
Joueurs de Valmorne : Nessa `#NEA-5678`, Kaelen `#KAN-2244`, Orhil `#ORL-8830`, Braise `#BRE-1907`, Sylve `#SYE-7710`.
Univers Valmorne : 7 races, 9 métiers, 12 armes, 18 créatures (les compétences viennent du pool commun) ; grille 40 × 30 ;
villes Valmorne-la-Basse (4 bâtiments) et Port-Cendre (2).

**Races, métiers et compétences** :
- Races et métiers de Valmorne et d'Ombrelieu avec leurs modificateurs et compétences propres, compétences
  des six personnages de Valmorne (raciale · métier · bonus), restrictions de l'armurerie : voir
  [`parcours-et-ecrans.md`](parcours-et-ecrans.md) et les planches elles-mêmes.
- Pool commun de 20 compétences : Acrobaties, Arcanes, Artisanat, Athlétisme, Discrétion, Dressage, Escamotage,
  Histoire, Intimidation, Investigation, Médecine, Nature, Navigation, Perception, Perspicacité, Persuasion,
  Survie, Technologie, Tromperie, Vision — liste définie dans [`univers-et-referentiels.md`](univers-et-referentiels.md).
- Univers officiels et monogrammes : Fantasy médiévale (FM), Far-West (FW), Cyberpunk (CY), Post-apocalyptique (PA),
  Piraterie / mers fantastiques (PI), Horreur gothique victorienne (HG), Space opera (SO), Urban fantasy contemporaine (UF).
- **[TRANCHÉ]** Base 10 pour chaque caractéristique avant modificateurs et répartition.

**Caractéristiques des personnages** (base 10 + race + métier + 6 points exactement ; ordre
FOR · DEX · CON · INT · SAG · CHA) :

| Personnage | Race · Métier | Points répartis | Scores | Modificateurs |
|---|---|---|---|---|
| Tamsin | Humaine · Rôdeuse | DEX +3, SAG +2, CON +1 | 11 · 14 · 11 · 10 · 13 · 11 | +0 · +2 · +0 · +0 · +1 · +0 |
| Nessa | Demi-elfe · Rôdeuse | DEX +3, CON +2, SAG +1 | 10 · 14 · 12 · 10 · 13 · 11 | +0 · +2 · +1 · +0 · +1 · +0 |
| Kaelen | Humain · Clerc | SAG +2, CON +2, CHA +2 | 11 · 9 · 12 · 10 · 14 · 13 | +0 · −1 · +1 · +0 · +2 · +1 |
| Orhil | Elfe · Mage | INT +4, DEX +2 | 9 · 14 · 9 · 16 · 10 · 10 | −1 · +2 · −1 · +3 · +0 · +0 |
| Braise | Demi-orque · Barbare | FOR +3, CON +3 | 16 · 10 · 14 · 9 · 10 · 10 | +3 · +0 · +2 · −1 · +0 · +0 |
| Sylve | Halfeline · Barde | CHA +2, DEX +2, CON +2 | 8 · 14 · 12 · 10 · 10 · 14 | −1 · +2 · +1 · +0 · +0 · +2 |
| Tanek | Humain · Voleur | DEX +4, CHA +2 | 11 · 16 · 10 · 10 · 9 · 13 | +0 · +3 · +0 · +0 · −1 · +1 |

Jets de dés et historique repris sur ces modificateurs (Nessa : 1d20 + 2 ; Braise : 1d20 + 3 ; Kaelen : 1d20 + 2).
PV, défense, vision et bonus d'objet restent **indicatifs**.

> Les dates des maquettes sont celles de septembre 2026 et tombent sur les bons jours de la semaine.

## 9. Contraintes techniques des planches

Format `.dc.html` : racine à taille fixe égale au cadre et au `$preview`, ligne `<script src="./support.js"></script>`
conservée telle quelle, `{{hole}}` = lookup pointé uniquement, `<sc-for>` / `<sc-if>` avec leurs `hint-*`,
liens de prototypage `<a href="Autre.dc.html">`, logique dans `class Component extends DCLogic`.
Un parcours dont les étapes partagent un état tient dans **une seule planche** (chaque planche a son propre état) ;
une prop d'énumération (`etape`) permet d'en afficher une étape précise quand la planche est importée ailleurs.
Accessibilité : vrais `<button>`, `<a href>`, `<input>` + `<label for>`, `aria-label` sur les boutons-icônes,
cibles ≥ 44 px, contraste ≥ 4.5:1. Icônes : SVG stroke inline, jamais d'emoji.

## 10. Accessibilité

Éléments interactifs réels (`button`, `a`, `input` + `label`), nom accessible sur toute icône seule, cibles ≥ 44 px,
contraste de texte ≥ 4,5:1 et d'élément d'état ≥ 3:1 dans les deux thèmes, focus visible (anneau accent de 2 px),
icônes en SVG stroke inline, `prefers-reduced-motion` respecté.

**[TRANCHÉ]** Une correction d'accessibilité (valeur de token sous le contraste requis, composant non accessible…)
est décidée de manière autonome par la personne qui la constate : elle ne bloque jamais un ticket et n'est pas soumise
à la cliente. La correction est appliquée et justifiée dans la PR (ratio mesuré, par exemple) et met à jour ce
document.
