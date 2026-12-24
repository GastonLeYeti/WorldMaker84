# Parcours utilisateur et inventaire des écrans

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

> Ce document décrit l'application telle qu'elle a été **entièrement maquettée** — 37 planches interactives, dont
> **33 écrans**, **2 composants partagés** (`TabRail`, `AuthVisual`) et **2 planches de documentation** (anatomie du
> rail, les 4 étapes de création de fiche) — et sert de référence de navigation pour le développement. **[TRANCHÉ]**
> Le rail de marque-pages est remplacé par la barre de partie : les planches `TabRail` et « Anatomie du rail » ne font
> plus foi, ni les mentions de « rail » des autres planches. Le système
> visuel correspondant est décrit dans [`design-system-worldmaker84.md`](design-system-worldmaker84.md).
>
> Maquettes et rédaction produites à partir du cahier des charges et des demandes du client, intégrant le modèle de
> personnage (race et métier à modificateurs multiples, répartition de 6 points, trois compétences par origine,
> pool commun de 20 compétences, restrictions d'objets par race et par métier, composition d'un univers multivers).
> Les écarts et ajouts par rapport au cahier sont signalés explicitement plus bas ; les points encore ouverts sont
> listés en fin de document.

## Principe de navigation

L'application se divise en deux zones :

- **Hors partie** — landing publique, accès au compte, tableau de bord, planning, profil, création de partie.
  Navigation classique en pleine page, en-tête commun.
- **Dans une partie (« le shell »)** — une fois une partie ouverte, l'interface est un shell persistant dont la
  **barre de partie** reste en haut de chaque page : retour vers « Parties », nom de la partie avec son statut en
  seconde ligne, onglets à **libellés visibles** (nom accessible de l'onglet), et à droite « Écran de jeu ».
  Le téléphone n'est pas une cible : le plus petit gabarit est la tablette 1024 × 768.

L'information s'organise en Univers → Partie → Séance. Le vocabulaire est « Partie » (jamais « table » pour
désigner la partie) et « Séance ». Le **Combat** est un mode de la Carte, et les **Dés** une action globale de la barre
de partie : ni l'un ni l'autre n'est un onglet de plus à terme.

**[TRANCHÉ]** Chaque onglet de la barre de partie porte sa teinte propre (voir
[`design-system-worldmaker84.md`](design-system-worldmaker84.md)) ; l'onglet courant se lit par sa teinte et par sa
hauteur. La barre de partie ne se replie jamais : sur la carte en plein écran, elle reste un plan e1 au-dessus de la
carte, sans gouttière ni tranche à réserver. Le regroupement « Contenu / Rencontres » du prototype n'est pas retenu :
les onglets sont ceux du tableau ci-dessous.

**[TRANCHÉ]** Le client se reconnecte au canal temps réel à chaque changement d'onglet. Le HUD affiche un indicateur
discret « Reconnexion… » lorsque la connexion manque depuis plus d'une seconde.

**[OBLIGATOIRE]** Le contenu des onglets dépend du rôle contextuel sur la partie courante, jamais du compte :

| Rôle | Onglets |
|---|---|
| MJ | groupe « Jouer » : Carte, Combat, Fiches, Dés ; groupe « Préparer » : PNJ, Armes, Univers, Partie |
| Joueur | Carte, Ma fiche, PNJ rencontrés, Bible, Dés, Partie |
| Écran TV | Aucun onglet : la vue TV est hors shell, sans contrôle |

Un onglet dont la page n'existe pas encore n'est pas affiché dans une vraie partie. L'onglet **Combat** reste
**désactivé et visible** pour le MJ hors mode combat dans la page de démonstration du design system : la bascule
exploration / combat se fait depuis la Carte.

## Inventaire des écrans

### Parcours 0 — Espace personnel

| Écran | Accès | Rôle dans le parcours |
|---|---|---|
| Accueil public | Non connecté | Message du produit, scène de la table connectée et **carte d'accès** (voir ci-dessous) : se connecter ou créer un compte |
| Inscription | Non connecté | Onglet « Créer un compte » de la carte d'accès : pseudo, e-mail, mot de passe ; aperçu de l'identifiant lisible qui sera généré |
| Connexion | Non connecté | Onglet « Se connecter » de la carte d'accès ; redirection vers le tableau de bord |
| Mot de passe oublié | Non connecté | Étape de la carte d'accès, sans quitter la page ; réinitialisation par lien ; message identique que l'adresse existe ou non |
| Profil | Connecté | Identité, identifiant lisible à copier, historique des parties, **réglages de notifications**, suppression du compte |
| Planning | Connecté | Calendrier et séances à venir de toutes les parties — voir [`planning-et-seances.md`](planning-et-seances.md) |
| Proposer une séance | MJ | Popup de proposition, avec aperçu de l'e-mail envoyé |

**Carte d'accès [TRANCHÉ].** L'accueil porte une **seule carte d'accès** (`AccessCardComponent`) avec deux
onglets **Se connecter / Créer un compte** ; le mot de passe oublié est une étape de la même carte. Il n'y a pas de
pages séparées pour ces trois parcours côté utilisateur. Les adresses `/users/sign_in` et `/users/sign_up` restent
valides et affichent la même carte avec l'onglet correspondant : Devise y renvoie un visiteur non connecté, et le
lien de réinitialisation reçu par e-mail ouvre la carte à l'étape « nouveau mot de passe ». Ce choix remplace les
planches séparées Connexion, Inscription et Mot de passe oublié, qui ne font plus foi pour la structure ; leurs
champs, textes et règles restent valables. Une fenêtre flottante (popup) n'est pas retenue en V1.
Un utilisateur connecté voit un bouton « Se déconnecter » (POST) dans l'en-tête commun.

**Écran d'accueil [TRANCHÉ].** Il reprend le message et l'identité de la vitrine publique (voir
[`environnement-dev.md`](environnement-dev.md), « Vitrine publique ») ; tous ses textes sont dans `home.show` de
`config/locales/fr.yml`.

| Zone | Contenu |
|---|---|
| En-tête (plan e1) | Marque et deux liens : « Découvrir » (la vitrine) et « Accès au compte » (ancre vers la carte). Pas de bouton « Suivre le projet » : l'action de l'accueil est de se connecter |
| Héros, à gauche | Surtitre, titre « Un monde à vous, une partie connectée. », chapeau, lien « Découvrir toutes les fonctionnalités » |
| Héros, à droite | La carte d'accès réelle, devant la TV de la table du héros (carte et brouillard à l'état final, voilée) et les deux dés posés ; la scène animée est propre à la vitrine, l'accueil ne charge jamais la 3D |
| Sous le pli | Neuf tuiles (Partie, Univers, Fiche, PNJ, Carte, Dés, Combat, Écran TV, Planning), chacune teintée comme son onglet de la barre de partie et menant à sa section de la vitrine |
| Pied | Une phrase de présentation |

Sur écran étroit : titre, chapeau, lien, carte d'accès, puis les tuiles en une colonne ; la TV d'arrière-plan et les dés
sont masqués. L'accueil suit le thème de l'appareil et ne pose jamais `data-theme`. Les textes de la carte d'accès
parlent de « partie », jamais de « table » au sens de partie.

### Parcours 1 — Le MJ crée sa partie

| Écran | Rôle dans le parcours |
|---|---|
| Tableau de bord | Deux listes distinctes : « Vous menez » et « Vous jouez ». Point d'entrée vers chaque partie |
| Création 1 — Univers | Trois points de départ : les **8 univers officiels** (6 races chacun), l'**univers vierge**, ou **composer un univers**. Le choix d'un univers officiel affiche que son référentiel sera copié dans un univers propre à la partie |
| Création 1 bis — Composer un univers (multivers) | Voir le détail ci-dessous |
| Création 2 — Joueurs | **[TRANCHÉ]** Simple liste d'invités préparée par le MJ, jusqu'à 10 joueurs ; **aucune invitation n'est envoyée à la création** — le MJ les envoie ensuite depuis l'onglet Partie (par identifiant lisible ou code de partie partageable) |
| Création 3 bis — Peupler | **Inséré uniquement si l'univers choisi est vierge** : races, métiers, armurerie, créatures. Plus de compétences à créer — un encart indique que le pool commun est déjà disponible. Chaque race se crée avec ses six modificateurs et sa compétence raciale |
| Création 3 — Calibrage | Nom de la partie, **Pitch** (texte libre, peut rester vide, source de la bible de 10 à 20 pages, modifiable ensuite sans relancer la génération), taille petite / moyenne / grande (**10 / 30 / 50 PNJ** générés à part par l'IA), nombre **X** d'éléments tirés **par section** du référentiel (armes, créatures… ; de 0 à « tout », 50 par défaut), récapitulatif — voir [`parties-et-generation.md`](parties-et-generation.md), « Taille de partie et peuplement » |
| Onglet Partie (MJ) | **Écran d'atterrissage après création** : statut de génération détaillé par lot (la bible y est un « livret d'univers 14 p. + guide du MJ 6 p., depuis votre Pitch »), relance en cas d'échec, joueurs et invitations (envoi des invitations préparées à l'étape Joueurs), mode TV (ouvrir, copier le lien, couper, régénérer, prolonger), séances, suppression. **[TRANCHÉ]** Le bloc « Pitch » permet de **publier** le Pitch aux joueurs puis de le **republier** après modification, et indique s'il n'a jamais été publié, s'il est publié à jour (avec la date) ou si le brouillon diffère de la version publiée ; la publication est définitive (aucune dépublication) |

**Écart assumé par rapport au cahier initial** : la validation de la création n'ouvre pas la carte mais l'onglet
Partie, au statut « en génération ». C'est ce que décrit le flux 4 de [`flux-temps-reel.md`](flux-temps-reel.md)
— la `Party` existe dès la validation de la dernière étape (**[TRANCHÉ]** : pas avant), le job peuple ensuite — et cela donne un endroit unique où suivre la
progression et relancer un échec. Ouvrir la carte tout de suite afficherait un écran vide sans explication.

**Non maquetté** : l'édition du Pitch après création, atteinte depuis le bloc « Pitch » de l'onglet Partie du MJ (voir
[`parties-et-generation.md`](parties-et-generation.md)).

#### Composer un univers (multivers) — détail

Trois colonnes :

1. **Univers sources** — les 8 univers officiels, chacun activable. Désactiver un univers **masque** ses éléments
   sans oublier les choix déjà faits ; chaque source indique combien de ses éléments sont retenus.
2. **Sélection par catégorie** — Races · Métiers · Arsenal, en multi-sélection. Chaque ligne affiche le nom,
   un **badge d'origine** (monogramme + nom court de l'univers) et le détail (modificateurs et compétence propre,
   ou dégâts et portée). Une ligne impliquée dans un doublon porte l'étiquette « Fusionné » ou « Côte à côte ».
3. **Votre univers** — nom de l'univers composé, total d'entrées par catégorie **après fusion**, et la liste des
   **doublons détectés**.

Règle des doublons (détection **par nom**, dans une même catégorie, parmi les éléments retenus), conforme à
[`univers-et-referentiels.md`](univers-et-referentiels.md) :

| Cas | Ce qui est créé | Ce qu'affiche l'écran |
|---|---|---|
| Contenu **identique** dans plusieurs univers | **Une seule entrée**, rattachée à tous ses univers d'origine | Étiquette « Fusionnés », le nom, badges d'origine FM + PI, et la phrase « une seule entrée est créée » |
| Contenu **différent** | **Une entrée par version, sous le même nom, telle quelle** | Étiquette « Conservés côte à côte », un bloc par version avec le même nom (« Humain »), ses badges d'origine et le détail qui les distingue ; la phrase « seul le badge d'origine les distingue. À vous de trier ensuite si besoin » |
| Mixte (deux versions identiques, une troisième différente) | Les identiques sont fusionnées entre elles, la différente est gardée à côté | Le bloc de la version fusionnée précise « Identique dans Horreur gothique : fusionné dans cette entrée » |

Le principe directeur demandé par le client — **l'utilisateur ne doit jamais se demander laquelle des entrées a
été retenue** — repose sur les badges d'origine, sans suffixe sur le nom. **[TRANCHÉ]** Le joueur qui voit deux
« Humain » à la création de fiche les distingue par le badge d'origine ; le MJ peut renommer une copie dans l'univers de
la partie. Le critère d'identité mécanique est défini dans
[`univers-et-referentiels.md`](univers-et-referentiels.md).

Les compétences ne se composent pas sur cet écran : la compétence raciale et la compétence de métier suivent leur
race ou leur métier, et la compétence bonus vient du pool commun. Le pied de page garde le stepper à 3 étapes.

### Parcours 2 — Le joueur rejoint

| Écran | Rôle dans le parcours |
|---|---|
| Rejoindre une partie | Deux entrées coexistantes : code de partie, ou invitations reçues à accepter |
| Création de la fiche personnage | **4 étapes séquentielles**, détaillées ci-dessous |
| Onglet Ma fiche | Caractéristiques et modificateurs, **trois compétences avec leur origine** (Raciale · Métier · Bonus), PV, défense, inventaire équipé / sac. Un objet hors restriction reste dans le sac sans action « Équiper », avec son motif ; niveau et poids retirés |
| Onglet Partie (joueur) | Rôle, prochaine séance (réponse de présence du joueur, décompte et réponses de chaque membre, MJ compris ; état vide sans séance à venir), Pitch publié, membres de la partie, quitter la partie. **[TRANCHÉ]** Le Pitch n'y apparaît que dans sa **version publiée** par le MJ (jamais le brouillon) ; tant que le MJ n'a jamais publié, rien du Pitch n'est transmis. **[TRANCHÉ]** Un MJ de la partie qui ouvre cette URL est redirigé vers son onglet Partie ; un MJ d'une autre partie, comme tout étranger, reçoit la page « introuvable » |
| Onglet Bible | Lecture seule du **Livret d'univers** (14 pages dans la maquette, généré à partir du Pitch du MJ) ; chapitres verrouillés tant que le MJ ne les révèle pas (**[TRANCHÉ]** : révélation chapitre par chapitre par le MJ). Une mention discrète « Texte généré à partir du Pitch, relu par le MJ » figure sur le Livret d'univers (**[TRANCHÉ]**). Le **Guide du MJ**, deuxième livret issu de la même génération, ne quitte pas le MJ et n'apparaît sur aucun écran joueur — voir [`parties-et-generation.md`](parties-et-generation.md) |
| Onglet PNJ rencontrés | **[TRANCHÉ]** Liste **collective, commune à toute la partie** : un PNJ révélé par la vision unifiée y entre pour tous les joueurs ; avec notes personnelles |

**Manque comblé** : le cahier initial décrit au flux 5 que l'acceptation d'une invitation « initie la création de
sa fiche de personnage », sans qu'aucun écran ne porte cette étape. Elle est désormais maquettée et le tableau de
bord affiche l'état intermédiaire « invitation acceptée, fiche à créer ».

#### Création de la fiche personnage — détail

Une seule planche porte les quatre étapes, parce que les choix doivent se transmettre d'une étape à l'autre ; une
planche de documentation les montre côte à côte.

| Étape | Contenu |
|---|---|
| 1. Race | Races du référentiel de l'univers ; chacune affiche ses **modificateurs de caractéristiques (bonus et malus)** et sa **compétence raciale** |
| 2. Métier | Choisi **indépendamment de la race** ; même structure — modificateurs et **compétence de métier** |
| 3. Caractéristiques | **6 points libres** à répartir entre les 6 caractéristiques, au-dessus des modificateurs déjà appliqués ; **[TRANCHÉ]** les 6 doivent tous être répartis pour que la fiche puisse être créée. Chaque caractéristique affiche sa **valeur construite en direct** avec sa décomposition : Base · Race · Métier · Points |
| 4. Compétence bonus | Une compétence parmi le **pool commun de 20**, identique pour tous les univers. Une compétence déjà acquise par la race ou le métier (même nom, sans tenir compte de la casse, des espaces de début et de fin, ni des accents) est désactivée, avec le motif « déjà acquise — raciale » ou « — métier » |

Un panneau « Aperçu de la fiche » reste visible à toutes les étapes et se met à jour en direct ; à la dernière
étape il sert de **récapitulatif final**, avec les **trois compétences distinctes** et leur origine. « Créer ma
fiche » n'apparaît qu'une fois la compétence bonus choisie.

### Parcours 3 — La carte

| Écran | Rôle dans le parcours |
|---|---|
| Carte — générer ou grille vide | État initial d'une partie sans carte : réglages de génération (dimensions, ambiance, villes ≤ 2, densité d'obstacles) et aperçu du tirage, ou grille vierge |
| Carte — éditeur | Palette d'outils (terrains, mur, ville, bâtiment, point de départ, gomme), annuler / rétablir, bascule du brouillard mémorisé, propriétés de l'élément sélectionné, **publication explicite aux joueurs** |
| Carte — MJ, exploration | Vision totale, rayon de vision par joueur avec forçage manuel, révélation de zone, entrée dans les villes |
| Carte — MJ, combat | Même carte, même en-tête : initiative, économie d'actions, zones ciblée et d'effet, ligne de vue bloquée |
| Carte — joueur | Brouillard à 3 états, barre de partie e1 (jamais repliée), barre du personnage, déplacement |

**Ajout** : le cahier initial ne décrivait pas comment une carte est produite ni modifiée après coup. Les maquettes
posent un parcours en trois temps — générer (ou partir d'une grille vide), puis retoucher dans l'éditeur, puis
publier — avec un statut « non publié » tant que la carte n'est pas ouverte aux joueurs.
**[TRANCHÉ]** : la publication est explicite ; avant elle, la carte reste invisible des joueurs.

### Parcours 4 — Les outils du MJ

| Écran | Rôle dans le parcours |
|---|---|
| Onglet Fiches | Vue consolidée des fiches de la partie, en **liste compacte par défaut** pour surveiller les PV, ou en carrousel ; le choix est mémorisé localement par navigateur (**[TRANCHÉ]**). Le détail affiche les **trois compétences avec leur origine**. Colonne et case « Vision » à la place du niveau, poids retirés du sac, modificateurs recalculés |
| Onglet PNJ | PNJ et créatures générés, attitude, révélation aux joueurs, placement sur la carte, création manuelle |
| Onglet Armes | Armurerie de l'univers, table triable, attribution à une fiche ; colonne « Restriction » avec un badge compact par arme, et panneau d'édition des **races autorisées** et **métiers autorisés** — voir ci-dessous |
| Onglet Univers | Référentiels ; **la suppression d'un élément utilisé par une fiche est bloquée, avec le motif écrit**. Vues Races et Métiers en édition ; **vue Compétences en lecture seule** — voir ci-dessous |

#### Onglet Univers — Races, Métiers, Compétences

La navigation de catégories bascule entre Races, Métiers et Compétences (Armurerie et Créatures renvoient vers
leurs onglets). Les vues Races et Métiers partagent un gabarit :

- **Liste** : nom, **modificateurs sous forme de chips** (bonus en cuivre, malus en danger, abréviations
  FOR DEX CON INT SAG CHA), compétence propre, fiches qui l'utilisent, et le **composant de suppression bloquée**.
- **Éditeur** sous la liste pour l'entrée sélectionnée : nom, compétence raciale (ou de métier) en champ texte, et
  **six champs de modificateur distincts**, un par caractéristique — pas un champ unique. Les modifications se
  reflètent en direct dans la ligne de la liste.

**Vue Compétences**, alignée sur le pool global : les 20 compétences du pool en deux colonnes, avec pour chacune le
personnage **de cette partie** qui l'a prise en bonus (ou « Aucune fiche »). Un badge « Pool commun · lecture seule »
remplace les boutons d'ajout et d'import ; une phrase explique que modifier le pool toucherait toutes les parties,
et que les compétences raciales et de métier s'éditent dans Races et Métiers. **[TRANCHÉ]** Le pool est figé en V1
et éditable par personne — l'écran est donc définitif sur ce point.

#### Onglet Armes — restrictions d'usage

- **Liste** : une colonne **Restriction** remplace les colonnes Catégorie et Poids. Chaque arme affiche
  « Libre », ou un **badge** résumant la règle (« Rôdeur », « Elfe, Demi-elfe », « 4 métiers », ou
  « Races · Métiers » quand les deux sont restreints). La règle complète est le nom accessible du badge : « Équipable par un personnage appartenant aux races Elfe, Demi-elfe, ou aux métiers Rôdeur » — la règle est un **OU** (voir [`armes-et-inventaire.md`](armes-et-inventaire.md)).
- **Édition** : deux groupes, **Races autorisées** et **Métiers autorisés**, chacun avec un interrupteur
  « Toutes les races » / « Tous les métiers » et des chips cochables ; une phrase de synthèse suit en direct, et une
  ligne rappelle que « toutes / tous » vaut absence de contrainte et n'ouvre pas l'objet à soi seule. La fiche
  de l'arme affiche dégâts, portée et nombre de **porteurs**.
- **Porteurs** : chaque porteur est marqué conforme ou « ne remplit plus la restriction » selon la règle en cours
  d'édition. **Aucune conséquence automatique n'est maquettée** — voir [`armes-et-inventaire.md`](armes-et-inventaire.md).

### Transverse

| Écran | Rôle |
|---|---|
| Popup Dés | Se pose au-dessus de l'écran courant, jamais une page : types de dé (lancer mixte), avantage / désavantage sur le type choisi, modificateurs, lancer virtuel animé en 3D ou saisie d'un résultat physique — voir [`systeme-de-des.md`](systeme-de-des.md). Exemple : Dextérité +2, bonus d'objet +1 (illustratif), couvert −1 |
| Popup Dés — états | Documentation des trois états, dont l'historique de la partie (qui vit dans l'onglet Dés, pas dans la popup) |
| TV — lien | Plus de page d'appairage : le mode TV s'ouvre par un **lien secret** depuis l'onglet Partie du MJ — voir [`vue-tv.md`](vue-tv.md). Les planches qui montrent le code court d'appairage sont obsolètes |
| Vue TV | Lecture seule, grands caractères, aucun contrôle |

### Planches hors écrans

| Planche | Rôle |
|---|---|
| Composants partagés (`TabRail`, `AuthVisual`) | Deux planches de composants réutilisés par les écrans, hors parcours utilisateur. `TabRail` est remplacé par la barre de partie |
| Anatomie du rail | Planche obsolète : le rail de marque-pages n'existe plus, remplacé par la barre de partie |
| Création de fiche — les 4 étapes | Planche de documentation qui affiche les quatre étapes côte à côte, en réutilisant l'écran de création lui-même |

## Choix d'interface réutilisables

- **Deux entrées symétriques ne doivent pas avoir de hiérarchie visuelle différente.** Sur le tableau de bord,
  « Créer une partie » et « Rejoindre une partie » sont deux portes vers une partie par des rôles opposés :
  même taille, même forme, seul le remplissage les distingue.
- **Une liste ne doit pas supposer la taille de l'écran.** Les fiches consolidées s'ouvrent en liste compacte,
  bonne pour surveiller des points de vie en combat ; le carrousel, bon pour consulter, reste disponible.
- **Les cartes d'une liste gardent une hauteur fixe** quel que soit leur état (prête, en génération, en échec) :
  l'état variable occupe un emplacement réservé, il ne pousse pas la carte.
- **Les règles métier se montrent, elles ne se découvrent pas au clic.** Suppression bloquée, peuplement partiel
  accepté, absence de contrôle MJ côté joueur, compétence déjà acquise, restriction d'objet, pool en lecture seule :
  chaque règle est écrite en clair à l'endroit où elle s'applique.
- **Une valeur calculée montre sa décomposition.** Une caractéristique n'affiche pas seulement son total :
  elle montre Base · Race · Métier · Points, pour que le joueur comprenne d'où vient chaque point.
- **La provenance reste visible.** Un élément pioché dans un autre univers garde son badge d'origine, et une
  compétence de fiche garde son étiquette Raciale / Métier / Bonus.
- **Un doublon dit toujours ce qui a été créé** : une entrée (fusion) ou plusieurs entrées de même nom,
  distinguées par leurs badges d'origine.
- **Une maquette n'invente pas de règle**. Ce qu'aucun document ne spécifie (niveaux, poids, emplacements) est retiré ;
  ce qui est affiché sans règle tranchée est marqué comme hypothèse. Les PV et la défense des maquettes sont
  indicatifs : le serveur les calcule par les formules de [`fiche-personnage.md`](fiche-personnage.md).

## État de la maquette

37 planches — 33 écrans, 2 composants partagés (`TabRail`, `AuthVisual`) et 2 planches de documentation
(anatomie du rail, les 4 étapes de création de fiche) —, toutes en français, dont l'essentiel est navigable et
interactif (sélections, carrousel, réponses de présence, outils de l'éditeur, lancer de dés, création de fiche en
4 étapes, composition multivers, édition des races, métiers et restrictions). Les données affichées sont cohérentes
d'un écran à l'autre : même compte, mêmes parties, mêmes joueurs, mêmes identifiants lisibles, mêmes races, métiers
et compétences pour chaque personnage, et des caractéristiques qui respectent toutes la formule
base 10 + race + métier + 6 points, reprises à l'identique dans les fiches, les jets de dés et l'historique.

## Cohérence avec le cahier des charges

Les écrans sont synchronisés avec le modèle de personnage décrit dans
[`univers-et-referentiels.md`](univers-et-referentiels.md) et [`fiche-personnage.md`](fiche-personnage.md) : pool
de compétences global, modificateurs de Race et de Job, restrictions d'`Armory`, Pitch et Bible sur `Party`, origine
multivers — voir aussi [`architecture.md`](architecture.md), [`armes-et-inventaire.md`](armes-et-inventaire.md),
[`parties-et-generation.md`](parties-et-generation.md), [`flux-temps-reel.md`](flux-temps-reel.md) (flux 5),
[`glossaire.md`](glossaire.md) et [`criteres-acceptation.md`](criteres-acceptation.md).

**Écarts entre maquettes et règles tranchées** : une fiche ne peut pas être validée sans ses 6 points répartis
(la maquette le permettait) ; les valeurs de PV et de défense affichées (27 / 34, 52 / 52…) sont remplacées par les
formules de [`fiche-personnage.md`](fiche-personnage.md), nettement plus basses ; la liste des 20 compétences est
celle de [`univers-et-referentiels.md`](univers-et-referentiels.md) ; la liste des PNJ rencontrés est collective.

**Hypothèses de maquette non confirmées** : bonus d'objet de la popup Dés. Les quatre emplacements d'équipement ne
sont pas une règle : un objet est équipé ou non.

**Non maquetté** : édition du Pitch après création. Les autres questions de fonctionnement sont tranchées dans
[`points-ouverts.md`](points-ouverts.md).
