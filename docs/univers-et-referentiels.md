# Univers et référentiels de jeu

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Moteur de résolution

Le système de règles repose sur un moteur de résolution **unique**, commun à tous les univers indépendamment de leur époque ou de leur genre (fantasy, contemporain, science-fiction...) : jet de d20 + modificateur de caractéristique, avec gestion de l'avantage et du désavantage (un dé du type désigné par le joueur est lancé deux fois ; on conserve le meilleur résultat en cas d'avantage, le pire en cas de désavantage). Voir [`systeme-de-des.md`](systeme-de-des.md) pour le détail du mécanisme.

**[TRANCHÉ]** Les 6 caractéristiques de base — Force, Dextérité, Constitution, Intelligence, Sagesse, Charisme — sont **fixes, identiques et communes à tous les univers**, y compris un univers vierge : ni 7ᵉ caractéristique propre à un genre, ni total de points variable d'un univers à l'autre. Le modificateur associé se calcule selon la formule standard `(score − 10) / 2`, arrondi vers le bas.

## Séparation moteur / contenu

| Catégorie | Éléments |
|---|---|
| Moteur (universel, fixe) | Résolution d20 + modificateur + avantage/désavantage ; les 6 caractéristiques de base et leur formule de modificateur |
| Contenu par `Universe` (éditable, copié à la création) | Races, métiers (`Job`), arsenaux (`Armory` — voir [`armes-et-inventaire.md`](armes-et-inventaire.md)), créatures (voir [`creatures.md`](creatures.md)) |
| Contenu global (partagé, non copié) | Compétences — voir « Compétences » ci-dessous, revu depuis la première version de ce document |
| Cas particulier | « Univers vierge » : ne contient que le moteur, aucun contenu par défaut — tout le référentiel est à créer par le MJ |

## Race et Métier : un modèle mécanique commun

**[TRANCHÉ]** La Race et le Métier suivent tous les deux le **même schéma enrichi**. Chacun porte :

- Un ou plusieurs **modificateurs de caractéristiques**, bonus et malus cumulables librement, portant exclusivement sur les **6 caractéristiques fixes** ci-dessus — jamais sur une compétence (un métier peut très bien donner +3 sur une caractéristique et −1 sur une autre en même temps, ex. Chasseur : Dextérité +3, Charisme −1).
- Une **compétence propre**, distincte du pool générique de compétences décrit plus bas — une capacité narrative ou mécanique spécifique (ex. « peut améliorer une arme grâce à des gemmes », « peut prélever vivres et peaux des cadavres »). **[TRANCHÉ]** Une compétence spéciale de race ou de métier est un **texte descriptif à la disposition du MJ**, sans effet automatisé en V1.

**[TRANCHÉ]** Race et Métier sont choisis **librement et indépendamment l'un de l'autre** par le joueur : aucun métier n'est réservé à une race précise, aucune matrice de compatibilité. Le Métier reste défini au niveau de l'`Universe` (comme la Race), pas rattaché à une race en particulier.

**[TRANCHÉ]** Chaque `Universe` officiel propose **6 races**. Un univers vierge ou custom (issu d'un multivers, voir plus bas) n'a aucune contrainte de nombre — au choix du MJ, y compris zéro race prédéfinie s'il compte tout construire lui-même.

## Compétences

**[TRANCHÉ]** Contrairement à ce que décrivait la première version de ce document, les compétences ne sont **plus propres à chaque `Universe`**. Elles forment un **pool global unique de 20**, partagé par l'ensemble des univers de la plateforme (officiels, custom, vierges) — simplification actée pour la V1, un retour à un référentiel personnalisable par univers restant envisageable pour une V2 mais hors périmètre actuel.

**[TRANCHÉ]** Ce pool est **figé en V1** : fourni en seed par la plateforme, **éditable par personne dans l'application** (aucun écran ni route de modification). Il vit dans le fichier de données **`seeds/skills.yml`**, que la cliente peut modifier sans toucher au code ; son chargement crée les compétences absentes et ne supprime ni ne renomme jamais une compétence existante.

**[TRANCHÉ]** Les 20 compétences du pool sont : Acrobaties, Arcanes, Artisanat, Athlétisme, Discrétion, Dressage, Escamotage, Histoire, Intimidation, Investigation, Médecine, Nature, Navigation, Perception, Perspicacité, Persuasion, Survie, Technologie, Tromperie, Vision. La compétence « Vision » agrandit le rayon de vision du personnage (voir [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md), « Rayon de vision »).

Conséquence directe sur l'intégrité référentielle (voir plus bas) : la vérification d'usage avant suppression d'une compétence porte désormais sur **l'ensemble des fiches de la plateforme**, pas seulement sur celles d'un univers donné. **[TRANCHÉ]** **Cloisonnement de l'usage** : comme le pool est figé en V1, aucune suppression n'est possible depuis l'interface ; celle-ci n'affiche que l'usage **dans la partie courante**, jamais un décompte plateforme.

## Compétences d'un personnage

**[TRANCHÉ]** Un personnage porte **trois compétences distinctes**, jamais une longue liste avec statut de maîtrise comme l'envisageait la première version de ce document :

1. La **compétence raciale**, octroyée automatiquement par la race choisie.
2. La **compétence de métier**, octroyée automatiquement par le métier choisi.
3. Une **compétence bonus**, choisie librement par le joueur dans le pool global des 20 — en plus des deux précédentes, jamais à leur place.

**[TRANCHÉ]** Une compétence maîtrisée apporte **+2** à un jet de d20 qui l'invoque. Quand la race et le métier portent la même compétence, elle ne compte qu'une fois et le joueur choisit une **seconde** compétence bonus dans le pool (voir [`fiche-personnage.md`](fiche-personnage.md)).

## Répartition libre des caractéristiques

**[TRANCHÉ]** Une fois race et métier choisis (et leurs modificateurs appliqués), le joueur répartit librement **6 points** entre les 6 caractéristiques de base. Ce total est fixe, identique quel que soit l'univers — voir la note sur les 6 caractéristiques en tête de document.

**Valeur finale d'une caractéristique** = valeur de base + modificateur(s) de race + modificateur(s) de métier + points librement répartis par le joueur sur cette caractéristique.

## Échelle de rareté

**[TRANCHÉ]** Les référentiels qui gradent leur contenu (arsenal, bestiaire) partagent une seule échelle de rareté, à cinq niveaux ordonnés : **commun, peu commun, rare, épique, légendaire**. Elle s'affiche par une teinte propre à chaque niveau, toujours accompagnée du mot et d'une icône (voir [`design-system-worldmaker84.md`](design-system-worldmaker84.md)). Elle est stockée en clés anglaises (`common`, `uncommon`, `rare`, `epic`, `legendary`) ; les libellés français viennent de `config/locales/fr.yml` (`rarities`), et le chargeur de seeds convertit les libellés des brouillons en clés (module `Rarity`). La rareté est facultative pour un objet d'arsenal et obligatoire pour une créature. Le tirage pondéré du peuplement s'appuie sur cette échelle (voir [`parties-et-generation.md`](parties-et-generation.md)).

## Univers vierge

Un « univers vierge » doit pouvoir être créé : il ne contient que le moteur (les 6 caractéristiques de base), aucun contenu par défaut — tout le référentiel (races, métiers, arsenaux, créatures) est à construire par le MJ depuis zéro. Le pool de compétences, lui, est déjà disponible puisqu'il est global (voir ci-dessus) — rien à créer de ce côté.

> **Précision** : un univers vierge (absence de contenu de référentiel) est un choix indépendant d'une carte vierge/grille vide (absence de génération procédurale de carte, voir [`parties-et-generation.md`](parties-et-generation.md)) — les deux coexistent à la création d'une partie sans être liés l'un à l'autre.

## Univers officiels

**[TRANCHÉ]** La plateforme propose **6 à 8 univers « officiels »**, prêts à jouer, fournis en seed avec leur référentiel complet (races, métiers, arsenal, quelques créatures) — attribut `officiel: true` sur `Universe`. Liste retenue :

- Fantasy médiévale
- Far-West
- Cyberpunk
- Post-apocalyptique
- Piraterie / mers fantastiques
- Horreur gothique victorienne
- Space opera
- Urban fantasy contemporaine

**[OBLIGATOIRE]** À la sélection d'un univers officiel par le MJ, son référentiel est **copié** dans un `Universe` propre à la **partie** — jamais une référence partagée : un univers n'est jamais réutilisé d'une partie à l'autre, et le MJ qui regénère un univers avec les mêmes paramètres obtient un univers neuf, avec une autre carte de base. Modifier une race copiée n'affecte ni le seed officiel, ni les autres parties qui en sont issues.

### Chargeur de seeds des univers officiels

Chaque univers officiel vit dans un dossier `seeds/<slug>/` : `universe.json` (au minimum `name`), `races.json`, `jobs.json`, `weapons.json`, `creatures.json` (clés en anglais, contenus en français ; les clés inconnues comme `reference` ou `pitch` sont ignorées). `db/seeds.rb` appelle `UniverseSeedLoader.load_all!`, qui charge chaque sous-dossier contenant un `universe.json` ; `UniverseSeedLoader.load!(dossier)` en charge un seul.

- Le chargement est **idempotent** : l'univers est retrouvé par son nom (créé une seule fois, officiel, sans propriétaire, donc en lecture seule) ; races, métiers, armes et créatures sont retrouvés par nom dans l'univers et mis à jour en place.
- `weapons.json` contient les armes **et les armures**. `category` vaut `"weapon"` (par défaut) ou `"armor"` ; `armor_value` est un entier ≥ 0, obligatoire pour une armure, toujours 0 (par défaut) pour une arme. Une armure protège et ne fait pas de dégâts : `damage`, `range`, `range_type`, `area_shape` et `area_size` y sont refusés, et `kind` est facultatif (`"melee"` par défaut, le seul genre sans type de portée).
- Le chargement est **transactionnel et strict** : toute entrée invalide lève `UniverseSeedLoader::InvalidSeed`, dont le message nomme le fichier et l'entrée, et rien n'est écrit.
- Règles vérifiées : `modifiers` de race et de métier uniquement sur les 6 caractéristiques (entiers) ; `hit_die` obligatoire pour un métier ; `allowed_races` / `allowed_jobs` d'une arme valent `"all"` ou une liste non vide de noms du même univers ; genre, type de portée, dégâts et portée d'arme valides ; rareté (libellé français converti par `Rarity.from_label`) obligatoire pour une créature, facultative pour une arme ; bornes des créatures (caractéristiques 1 à 30, PV 1 à 999, comportement 280 caractères) ; noms uniques dans un fichier.
- Aucune compétence du pool global n'est créée : les compétences de race et de métier sont du texte libre.

## Multivers : composer un univers custom à partir de plusieurs univers officiels

**[TRANCHÉ]** En plus de partir d'un univers officiel tel quel ou d'un univers vierge, le MJ peut composer un **univers custom** en piochant des éléments dans **plusieurs univers officiels à la fois** :

- **Granularité** : sélection **à la carte, élément par élément** (une race précise ici, un métier précis là, une arme précise ailleurs) — pas une sélection d'univers entiers en bloc.
- **Doublons de noms** : résolus **par type de contenu**, pas par une règle unique :
  - Deux entrées de même nom et **mécaniquement identiques** → **fusionnées** en une seule. **[TRANCHÉ]** Critère d'identité mécanique : pour une race ou un métier, mêmes modificateurs, mêmes compétences propres, mêmes restrictions ; pour une arme, **tous les champs mécaniques comptent** (dégâts, portée, armure, restrictions). La description est toujours exclue.
  - Deux entrées de même nom mais dont le **contenu mécanique diffère** (ex. deux armes appelées « Couteau » avec des dégâts différents) → **coexistent** telles quelles dans le référentiel du MJ, à charge pour lui de trier ensuite si besoin. **[TRANCHÉ]** Le MJ peut **renommer une copie** dans l'univers de la partie ; côté joueur, le badge d'origine distingue les doublons.
- **Créatures** **[TRANCHÉ]** : les créatures se piochent comme les races et les métiers, avec les mêmes règles de doublons.
- **Plafond** : aucun, au-delà d'une éventuelle contrainte technique laissée à l'appréciation du prestataire.
- Ce mécanisme ne pose aucune contrainte de compatibilité entre éléments piochés (une race et un métier restent indépendants l'un de l'autre, voir plus haut) — le multivers n'introduit donc pas de nouvelle règle de validation croisée.

## Intégrité référentielle

**[TRANCHÉ]** La suppression d'une race, d'un métier ou d'un objet déjà utilisé par au moins une fiche de personnage existante est **bloquée** — et, pour une compétence, sur l'ensemble de la plateforme puisque le pool est désormais global (voir plus haut). La règle se montre avant le clic : la **commande de suppression est désactivée et le motif est affiché en clair à côté** (éléments utilisés, fiches concernées), plutôt qu'une erreur découverte au clic. Le MJ doit d'abord retirer l'élément de toutes les fiches concernées avant de pouvoir le supprimer du référentiel.

**[TRANCHÉ]** Modifier les modificateurs d'une race ou d'un métier déjà utilisé **recalcule** les fiches concernées côté serveur ; avant d'enregistrer, le MJ est prévenu : « N fiches seront recalculées ».

**[OBLIGATOIRE]** Le serveur refuse la suppression en toute hypothèse : l'interface ne remplace jamais le contrôle serveur, y compris si la requête est forgée. Aucune suppression en cascade, aucun archivage silencieux — la protection est stricte et visible.

## Ce que montrent les maquettes, et ce qu'elles révèlent

> Section rédigée en confrontant ce document aux écrans maquettés
> ([`parcours-et-ecrans.md`](parcours-et-ecrans.md)).

**Ce que montrent les maquettes** :

- **Onglet Univers › Compétences** : le pool commun de 20 s'affiche **en lecture seule**, avec, pour chaque compétence, les fiches **de la partie courante** qui l'ont prise en bonus. Plus de compétences propres à l'univers, plus de bouton d'ajout ni d'import.
- **Étape « Peupler » d'un univers vierge** : races, métiers, armurerie, créatures — **plus de compétences** à créer ; chaque race se crée avec ses modificateurs et sa compétence raciale.
- **Onglet Univers › Races et Métiers** : un champ de modificateur par caractéristique (six steppers), un champ texte pour la compétence propre, suppression bloquée avec le motif écrit.
- **Composition multivers** : un doublon de contenu différent garde **son nom d'origine, tel quel** (« Humain » et « Humain ») ; seul un **badge d'origine** (monogramme d'univers) distingue les versions, sans suffixe.

**Points tranchés** :

- **[TRANCHÉ] Restrictions d'une arme importée** : les races et métiers non retenus dans l'univers composé sont retirés de sa restriction, une liste vidée ne devient jamais « toutes / tous », et une arme que plus aucune race ni aucun métier retenus ne peut équiper n'est pas importée — voir [`armes-et-inventaire.md`](armes-et-inventaire.md).
- **Données de maquette** : les noms du pool de l'écran maquetté sont ceux de la liste ci-dessus. Les univers officiels de l'écran multivers ne montrent qu'un échantillon de leurs races, pas les 6 prévues.
