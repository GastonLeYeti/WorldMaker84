# Design system WorldMaker84 — v2 « sombre épuré »

> Document de référence des maquettes (canvas Design « WorldMaker84 — Maquettes », **37 planches**).
> Ce document et les maquettes qu'il décrit ont été produits
> à partir du cahier des charges du projet. Les arbitrages de conception y sont signalés comme tels, synchronisés
> avec la spécification fonctionnelle (pool de compétences en lecture seule, doublons multivers sans suffixe,
> données de maquette recalculées).
>
> Compléments : [`parcours-et-ecrans.md`](parcours-et-ecrans.md) pour l'inventaire des écrans et la navigation,
> [`planning-et-seances.md`](planning-et-seances.md) pour la fonctionnalité de séances.

## 1. Direction

La v1 empilait verre dépoli, grain, halos, dégradés et ombres portées : lisible, mais daté et bruyant.
La v2 garde l'identité (fond sombre, cuivre, Instrument Serif) et retire l'ornement. Règle générale :
**surfaces plates, hairlines 1 px en `inset`, boutons pleins en pilule, une seule ombre dans toute l'application
(les popups), beaucoup d'air, hiérarchie portée par la taille et le poids du texte, pas par des effets.**

Seule exception : la carte de jeu (terrains en aplats, grille, cercles de vision, halos de torche) garde ses
dégradés radiaux — c'est le jeu, pas le chrome. Les panneaux HUD posés dessus sont opaques, jamais translucides.

## 2. Tokens

| Rôle | Valeur |
|---|---|
| Fond page | `#0E0D0C` |
| Surface (cartes, panneaux, HUD) | `#151413` |
| Surface 2 (inputs, pastilles, pistes) | `#1D1B19` |
| Hairline | `rgba(244,239,231,0.10)` — toujours `box-shadow: inset 0 0 0 1px …`, jamais `border` |
| Hairline forte | `rgba(244,239,231,0.18)` (bouton secondaire) |
| Encre | `#F4EFE7` · Encre 2 `rgba(244,239,231,0.66)` · Encre 3 `rgba(244,239,231,0.52)` (plancher de contraste : ≥ 4,5:1 sur fond page, surface et surface 2) |
| Accent cuivre | `#E0A83A` · texte sur cuivre `#17120A` · fond doux `rgba(224,168,58,0.14)` · texte cuivre `#F0BE52` |
| Vision / succès | `#56D8B2` · texte `#7FDFC0` · fond doux `rgba(86,216,178,0.14)` |
| Danger | `#F2705E` · texte `#FF9E8F` · fond `rgba(242,112,94,0.14)` |
| Popup | fond `#17140F` (jeton `--color-popup`) ; ombre `--shadow-popup`, seule ombre de l'application ; rayon `--radius-popup` (20) |
| Parchemin (fiche, bible, e-mail, création de fiche) | fond `#F2EAD9` · surface `#FBF6EC` · encre `#2B2318` · encre 2 `#6B5B45` · hairline `rgba(43,35,24,0.12)` · cuivre foncé `#8A5A12` |
| Parchemin — bonus / malus | bonus : fond `rgba(138,90,18,0.12)`, texte `#82540F` · malus : fond `rgba(154,59,42,0.10)`, texte `#9A3B2A` (contraste ≥ 4,5:1 vérifié sur `#F2EAD9` et sur `#FBF6EC`) |

Mouvement : une durée `--motion-duration` (200 ms) et une courbe `--motion-ease` (`cubic-bezier(0.4, 0, 0.2, 1)`)
pour toute transition d'état. Sous `prefers-reduced-motion: reduce`, les transitions sont supprimées : l'état change
instantanément.

Couleurs d'onglets (inchangées v1) : carte `#4FC2A8`, combat `#F2705E`, fiches `#E58A5E`, pnj `#A98BE8`,
bible `#A7BE55`, dés `#E0A83A`, armes `#D4A15A`, univers `#6FAEE0`, partie `#8FA6A0`.

## 3. Typographie

- **Instrument Serif** (display, 400) : hero landing 88 px, h1 page 40–48 px, titres de bloc 22–24 px, chiffres clés.
- **Manrope** (UI) : corps 14/1.5, libellé 13, légende 12, eyebrow 11 px `700 / 0.14em / uppercase / encre 3`.
- **Spectral** (narratif) : bible, descriptions de PNJ, noms de compétences sur une fiche, 15–18 px / 1.6, mesure ≈ 62 caractères.
- Chiffres : `font-variant-numeric: tabular-nums` partout où une valeur peut changer. Malus écrits avec le signe moins typographique « − » (U+2212).

## 4. Composants

### Socle

- **Bouton primaire** : 44 px (52 en hero), `border-radius: 999px`, fond `#E0A83A`, texte `#17120A`, 700.
- **Secondaire** : fond transparent, `inset 0 0 0 1px rgba(244,239,231,0.18)`, texte encre, 600.
- **Tertiaire** : texte encre 2, sans contour. **Danger** : fond `rgba(242,112,94,0.14)`, texte `#FF9E8F`.
- **Icône seule** : 44 × 44, pilule, `aria-label` obligatoire.
- **Carte / panneau** : `#151413`, rayon 16, hairline inset, padding 24, aucune ombre. Sélection : `inset 0 0 0 2px #E0A83A`.
- **Input** : 48 px, rayon 12, fond `#1D1B19`, hairline, `<label>` 13 px au-dessus.
- **Champ multiligne** (texte libre long, comme le Pitch) : `FieldComponent` avec `multiline: true`, qui rend un `<textarea>` (classe `ds-field__input--multiline`) ; mêmes rayon, fond, hairline et `<label>` que l'Input, hauteur minimale de 4 hauteurs d'Input, padding 14 × 16 px, interligne 1,55 ; redimensionnable verticalement.
- **Segmented** : piste `#1D1B19` en pilule, segment actif **blanc `#F4EFE7` sur texte `#0E0D0C`** (le contraste plutôt que la couleur). La pastille du segment actif est un indicateur distinct (`aria-hidden`) qui
  glisse d'un segment à l'autre (`transform` et largeur, durée et courbe de mouvement) ; sans animation au premier
  rendu ni au redimensionnement, ni sous `prefers-reduced-motion`. Les boutons restent des `aria-pressed`.
- **Interrupteur** : piste 38 × 22 en pilule (cuivre si actif, surface 2 + hairline sinon), pastille 18 px ; `<label for>` + `<input type="checkbox">` visuellement masqué.
- **Chip** 28 px pilule ; **badge de statut** = point 8 px + libellé 12 px 600 (cuivre / vision / danger / encre 3).
- **Ligne de liste** : 44–56 px, séparateur `inset 0 -1px 0`, pas de fond ; **barre de progression** : piste `#1D1B19`, remplissage cuivre plein.
- **Carte de table** (`PartyCardComponent`, tableau de bord) : carte/panneau en lien vers l'onglet Partie de la table selon le rôle, **hauteur fixe 148 px** quel que soit l'état ; sigle décoratif 72 px (initiale du dernier mot du nom, lue après un article élidé (« d'Ombrelieu » donne O), en Instrument Serif, surface 2, `aria-hidden`, sans couleur par table), nom 24 px tronqué, ligne de détail 13 px calculée par le serveur (nombre de joueurs, ou MJ par sa projection publique), emplacement d'état réservé de 28 px en bas (motif d'échec écrit en clair), badge de statut en haut à droite et chevron décoratif en bas. Survol : surface 2.
- **Popup** : `#17140F`, rayon 20, hairline, `box-shadow: 0 24px 48px -24px rgba(0,0,0,0.8)` — la seule ombre autorisée. Implémentée par `PopupComponent` en `<dialog>` modal natif : focus piégé, Échap la ferme, le focus revient sur le bouton qui l'a ouverte, nom accessible par son titre ; apparition fondue (désactivée sous `prefers-reduced-motion`) ; un clic à l'extérieur ne la ferme pas (un texte saisi ne se perd pas par accident).
- **Cellule de calendrier** : rayon `--radius-cell` (10), surface 2 quand elle porte un événement, hairline légère sinon, anneau cuivre pour aujourd'hui ; pastille d'événement de rayon `--radius-event` (6), texte de 10 px (la pastille rendue mesure environ 18 px de haut), pleine pour les tables menées, teintée pour celles où l'on joue.
- **Aperçu d'e-mail** : rendu sur les tokens parchemin, pour qu'on voie tout de suite que c'est un message sortant et non un écran de l'application.
- **Suppression bloquée** : dans la colonne d'actions (250 px), bouton modifier + bouton cadenas **désactivé** (`#151413`, hairline, encre 3) avec la note « Utilisée par N fiches — suppression impossible » en texte à côté et en nom accessible ; sans fiche, bouton supprimer en danger. Réutilisé à l'identique pour races, métiers et objets (plus pour les compétences le pool est en lecture seule).
- **Rail d'onglets** (`TabRail.dc.html`, composant partagé) : onglet actif = pastille pleine 84 × 52 dans la couleur de l'onglet,
  texte `#0E0D0C` ; inactif = 56 × 52 surface + tranche colorée `inset -3px 0 0` ; désactivé = éteint ; replié = tranche de 20 px.
  Le libellé sort au survol **et au focus clavier** (c'est le nom accessible, pas une infobulle).
- **Panneau d'accès** (`AccessPanelComponent`) : `AuthVisual` (carte de jeu stylisée construite avec les seuls tokens, décorative, `aria-hidden`, sans donnée de compte) à gauche, **carte d'accès** (`AccessCardComponent`) à droite. La carte a une liste d'onglets déclarée (`AccessCardComponent::TABS`, rôles `tablist` / `tab` / `tabpanel`, pastille glissante comme le Segmented) ; l'onglet « Se connecter » porte trois étapes (connexion, mot de passe oublié, nouveau mot de passe), l'étape courante étant la seule sans l'attribut `hidden`. Les messages du serveur s'affichent dans la carte, sous les onglets, au même endroit pour toutes les étapes. L'étape « nouveau mot de passe » n'a pas de planche : deux champs, aide « n caractères minimum », erreur sous le champ concerné et reliée par `aria-describedby`. Sous 900 px, le visuel disparaît.
- **Avatar généré** (`AvatarComponent`) : pastille ronde (`--radius-pill`) de 40 px (`md`) ou 72 px (`lg`, page Profil, à gauche du champ pseudo), initiales en Instrument Serif ; décoratif (`aria-hidden`, le pseudo est toujours affiché à côté), jamais focalisable ni interactif, sans bouton de changement. Il dérive du seul pseudo (aucun fichier, e-mail ni service tiers). Initiales : première lettre des deux premiers mots du pseudo (séparateurs espace, `_`, `-`, `.`), ou deux premières lettres d'un mot unique, en majuscules, accents conservés ; « ? » si rien n'est exploitable. Teinte : l'une de trois (neutre surface 2 + hairline / cuivre doux + `#F0BE52` / vision doux + `#7FDFC0`), choisie par un CRC32 du pseudo en minuscules, donc stable. Contrastes texte/fond calculés : neutre 15,0:1, cuivre 8,4:1, vision 8,8:1 (minimum exigé 4,5:1).
- **Message flash** (`FlashMessagesComponent`, gabarit commun) : bandeau de 14 × 16 px de padding, rayon 12, pictogramme 18 px ; information = fond cuivre doux, pictogramme `#F0BE52`, `role="status"` ; alerte = fond danger doux, pictogramme `#FF9E8F`, `role="alert"` ; texte encre 13 px (contraste ≥ 4,5:1). Une page qui porte son propre `<main>` (tableau de bord, profil) le rend dedans, en tête ; les autres pages le reçoivent du gabarit, au-dessus du contenu. La carte d'accès affiche ses messages elle-même. « Vous êtes déjà connecté(e). » (Devise) est une information, pas une alerte.
- **Mouvement** : toute transition utilise `--motion-duration` et `--motion-ease` (états des boutons, champs, cartes, interrupteur, onglets, changement d'étape avec hauteur de carte qui s'ajuste) et est supprimée sous `prefers-reduced-motion`.

### Composants du modèle de personnage et des restrictions

- **Chip de modificateur** : chip pilule, 12 px 700, abréviation de caractéristique + valeur signée (« FOR +1 », « CHA −1 »).
  Sur fond sombre, bonus = fond cuivre doux + texte `#F0BE52`, malus = fond danger doux + texte `#FF9E8F`.
  Sur parchemin, tokens « bonus / malus » du §2. Un modificateur nul ne s'affiche pas en chip.
- **Stepper de modificateur** : libellé de la caractéristique, bouton − (44 px), valeur au centre, bouton + (44 px).
  Valeur positive en cuivre, négative en danger, nulle en encre 3 et écrite « 0 ». `aria-label` explicite sur chaque
  bouton (« Diminuer le modificateur de Force de Humain »). Six steppers distincts, jamais un champ unique. Variante
  compacte (étape Peupler) : abréviation FOR… CHA en libellé, deux colonnes de trois.
- **Tuile de caractéristique décomposée** (création de fiche, parchemin) : nom, **total en grand** (Instrument Serif),
  modificateur dérivé, puis la décomposition **Base · Race · Métier · Points** — les termes nuls restent visibles en
  encre 2, pour que la construction se lise sans calcul mental. Boutons −/+ de 44 px sur la part « Points ».
- **Étiquette d'origine de compétence** : eyebrow 11 px uppercase (« Raciale · Humaine », « Métier · Rôdeuse »,
  « Bonus · pool commun ») au-dessus du nom de la compétence en Spectral. Sur une fiche, trois cartes côte à côte ;
  dans un panneau MJ, trois lignes origine à gauche, nom à droite.
- **Grille de choix exclusif avec motif d'indisponibilité** (pool de 20 compétences) : boutons 44 px, sélection unique.
  Un choix indisponible est `disabled`, barré, et porte son motif en clair (« déjà acquise — raciale »).
- **Badge de restriction** (liste d'objets) : « Libre » en encre 3 sans fond quand rien n'est restreint ; sinon chip
  28 px en cuivre doux, petite icône cadenas, libellé compact (« Rôdeur », « Elfe, Demi-elfe », « 4 métiers »,
  « Races · Métiers »), ellipse si nécessaire. **La règle complète est le nom accessible** (`aria-label` + `title`) :
  « Équipable par un personnage appartenant aux races Elfe, Demi-elfe, ou aux métiers Rôdeur. » (règle en OU)
- **Chips cochables avec interrupteur « Tous »** (édition de restriction) : un interrupteur « Toutes les races » /
  « Tous les métiers » en tête de groupe ; dessous, une chip `<button aria-pressed>` par valeur (cochée = cuivre doux
  + coche, non cochée = hairline). Quand « Tous » est actif, les chips sont désactivées et une ligne le dit. Une phrase
  de synthèse sous les groupes reformule la règle en direct, suivie d'un rappel : « toutes / tous » vaut absence de
  contrainte de ce côté et n'ouvre pas l'objet à soi seule.
- **Badge d'origine** (composition multivers) : chip 24 px, surface 2, contenant un **monogramme** d'univers
  (10 px 700 sur fond `#0E0D0C` : FM, FW, CY, PA, PI, HG, SO, UF) suivi du nom court. **Pas de couleur par univers.**
- **Carte de doublon** : surface 2, rayon 12 ; en tête le nom, la catégorie et un verdict en chip —
  **« Fusionnés »** (vision doux) ou **« Conservés côte à côte »** (cuivre doux). Puis un bloc par entrée créée avec
  **« Nom : … »** — le nom d'origine, jamais suffixé —, le détail qui la caractérise et ses badges
  d'origine ; une phrase explique la décision.

### Composants en lecture seule

- **Badge « lecture seule »** : pilule 44 px en surface `#151413` + hairline, icône cadenas et libellé encre 2
  (« Pool commun · lecture seule »), placé là où se trouveraient les actions d'ajout. Ce n'est pas un bouton : il
  annonce l'absence d'action au lieu de la cacher.
- **Encart « déjà disponible »** : panneau surface + hairline, coche en vision, titre 13 px 700 et une phrase ; il
  remplace une catégorie qui n'a plus à être créée (compétences dans l'étape Peupler).
- **Objet non équipable** (sac, parchemin) : la ligne garde le nom et le détail ; l'action « Équiper » disparaît et
  une ligne de motif 11 px 600 en malus parchemin `#9A3B2A` la remplace (« Non équipable : réservée aux métiers
  Clerc, Paladin »).

## 5. Mise en page

| Contexte | Gabarit | Padding |
|---|---|---|
| Hors shell (landing, accès, dashboard, création, planning) | 1440 × 1024 | `40px 64px`, colonne max 1120 |
| Shell MJ | 1440 × 900 | `36px 100px 36px 40px` (gouttière de rail à droite) |
| Shell joueur (tablette), création de fiche | 1024 × 768 | `28px 84px 28px 28px` en shell ; `32px 48px` hors shell |
| TV | 1280 × 720 | centré, aucun contrôle |

En-tête de page : eyebrow + h1 + sous-titre à gauche, actions alignées en bas à droite. Grilles `gap: 24px`,
sections `gap: 40px`, intérieur de carte `gap: 16px`. Alignement à gauche par défaut.
Les pages hors shell partagent un en-tête commun : wordmark, navigation (Mes tables · Planning), identifiant, avatar.
Écran à trois colonnes (composition multivers) : 248 px · flexible · 404 px, `gap: 24px`.

## 6. Le parcours maquetté

0. **Espace personnel** — Landing → Connexion / Inscription → Mot de passe oublié → Profil → **Planning** → **Proposer une séance** (+ composant AuthVisual).
1. **Le MJ crée sa table** — Dashboard → Création 1 (vos univers · officiels · vierge · **composer**) → [1 bis : composer un univers multivers] → 2 (joueurs) → [3 bis : peupler si univers vierge] → 3 (calibrage, avec Pitch) → **onglet Partie en génération**.
2. **Le joueur rejoint** — Rejoindre (code ou invitation) → **Création de la fiche en 4 étapes** (race · métier · caractéristiques · compétence bonus) → Ma fiche → Partie / Bible / PNJ rencontrés.
3. **La carte** — Générer ou grille vide → Éditeur → publier → Exploration ⇄ Combat ; vue joueur.
4. **Les outils du MJ** — Fiches consolidées, PNJ, Armes (**restrictions**), Univers (**races et métiers en édition, pool en lecture seule**).
5. **Transverse** — popup Dés (en situation + états), appairage TV, vue TV, anatomie du rail.

Le détail écran par écran est dans [`parcours-et-ecrans.md`](parcours-et-ecrans.md).

## 7. Arbitrages de conception

1. **« Lancer la génération » ouvre l'onglet Partie, pas la carte.** La `Party` existe dès la soumission au statut
   « en génération » (flux 4 du cahier des charges) ; l'onglet Partie est le seul endroit qui montre la progression par lot
   et qui porte la relance en cas d'échec.
2. **La carte se crée en trois temps** : génération paramétrée (ou grille vide), puis éditeur, puis publication explicite. **[À VALIDER]**
3. **Une invitation acceptée mène à la création de fiche**, pas directement à la table.
4. **Brouillard collectif, rencontres individuelles.** **[À VALIDER]**
5. **Suppression bloquée rendue visible** : bouton éteint et motif écrit, plutôt qu'une erreur au clic.
6. **Mode TV par un lien secret, propre à la partie**, ouvert depuis l'onglet Partie du MJ (plus de code d'appairage) — voir [`vue-tv.md`](vue-tv.md).
7. **Le composant Dés est une popup**, jamais une page ; l'historique vit dans l'onglet Dés.
8. **L'onglet Combat est désactivé, pas masqué**, hors mode combat.
9. **Le planning est une page à part, pas un onglet de partie**, parce qu'il agrège plusieurs tables : il ne peut
   pas vivre dans le shell d'une partie donnée.
10. **Le MJ propose, les joueurs répondent** — pas de sondage multi-dates. L'interface reflète cette asymétrie :
    boutons de réponse côté joueur, décompte et relance côté MJ.
11. **La création de fiche est une seule planche à état partagé**, pas quatre écrans séparés : les choix de race et
    de métier conditionnent la répartition et l'exclusion du pool. Une planche de documentation montre les
    quatre étapes côte à côte en réutilisant l'écran lui-même.
12. **Pas de couleur par univers d'origine.** Le système réserve la couleur à l'accent, aux statuts et aux onglets ;
    huit couleurs d'univers l'auraient fait exploser. L'origine se lit par un monogramme.
13. **Un doublon dit toujours ce qui a été créé** : une entrée s'il est fusionné (contenu identique), une entrée par
    version, **sous le même nom, sans suffixe**, s'il est conservé côte à côte (contenu différent) — les badges
    d'origine les distinguent. **[À VALIDER côté joueur]**
14. **Une restriction d'objet se lit en OU** — race autorisée ou métier autorisé, **[TRANCHÉ]** — et **est résumée
    dans la liste, détaillée à l'édition** ; le résumé ne remplace jamais la règle complète, portée par le nom
    accessible. Un porteur qui ne remplit plus la restriction est **signalé**, sans conséquence automatique.
    **[À VALIDER]**
15. **Le pool global se montre, il ne s'édite pas depuis un univers.** **[TRANCHÉ]** Un MJ ne peut pas modifier une
    liste partagée par toutes les tables ; l'écran l'annonce par un badge « lecture seule » plutôt que par des
    boutons éteints. Seul l'usage **dans la table courante** est affiché, jamais un décompte plateforme — le pool
    est figé en V1, éditable par personne.
16. **La bible se lit à deux niveaux** : le livret d'univers côté joueur (onglet Bible, chapitres révélés par le MJ)
    et le guide du MJ, qui n'apparaît sur aucun écran joueur. La carte de génération de l'onglet Partie annonce les
    deux.
17. **Une valeur non spécifiée n'est pas inventée.** Niveaux et poids retirés ; PV, défense et base 10 conservés parce
    que la fiche doit les afficher, mais signalés comme hypothèses dans les documents.

## 8. Données de référence des maquettes

Compte : **Gaston** `#GAN-1234` (format : 2 premières lettres du pseudo + dernière lettre + 4 chiffres, figé à l'inscription).
Tables MJ : *Les Cendres de Valmorne* (prête, 5/10, TV appairée, code `7QR2`, séance le samedi 26 septembre),
*Sous les Racines d'Ombrelieu* (en génération), *Le Pacte du Sel* (échec).
Tables jouées : *La Marche des Neuf Portes* (MJ Ambre `#AME-5678`, personnage Tamsin, Humaine rôdeuse, séance le mardi 22 septembre),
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
  Religion, Représentation, Survie, Tromperie. **Liste de maquette** — le cahier fixe le nombre, pas ces 20 noms.
- Univers officiels et monogrammes : Fantasy médiévale (FM), Far-West (FW), Cyberpunk (CY), Post-apocalyptique (PA),
  Piraterie / mers fantastiques (PI), Horreur gothique victorienne (HG), Space opera (SO), Urban fantasy contemporaine (UF).
- **Hypothèse de maquette** : base 10 pour chaque caractéristique avant modificateurs et répartition.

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
contraste de texte ≥ 4,5:1, focus visible, icônes en SVG stroke inline.

**[TRANCHÉ]** Une correction d'accessibilité (valeur de token sous le contraste requis, composant non accessible…)
est décidée de manière autonome par la personne qui la constate : elle ne bloque jamais un ticket et n'est pas soumise
à la cliente. La correction est appliquée et justifiée dans la PR (ratio mesuré, par exemple) et met à jour ce
document. Contrastes de référence des textes en encre sur les trois fonds sombres (page, surface, surface 2) :
Encre 2 de 7,2 à 7,7:1, Encre 3 de 4,95 à 5,11:1.
