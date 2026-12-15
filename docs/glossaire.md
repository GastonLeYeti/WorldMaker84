# Glossaire

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

- **MJ (Maître du Jeu)** : utilisateur qui crée et anime une partie, avec accès complet à son contenu.
- **Party (partie)** : une campagne de jeu, rattachée à un `Universe`, réunissant un MJ et les joueurs qu'il a invités.
- **Universe (univers)** : cadre narratif et référentiel de contenu (races, métiers, arsenal, créatures), propre à une seule partie : il n'est jamais réutilisé dans une autre partie. Les compétences n'en font pas partie : voir « Pool de compétences ».
- **Bible** : l'ensemble généré à partir du Pitch à la création d'une partie. Elle se compose de deux livrets : le **Livret d'univers** (10 à 20 pages, préquel et monde, lisible par les joueurs) et le **Guide du MJ** (conduite de campagne, réservé au MJ).
- **PNJ** : personnage non-joueur, généré automatiquement ou créé manuellement par le MJ.
- **Brouillard de guerre** : mécanisme masquant tout ou partie de la carte selon ce que les personnages ont effectivement pu voir.
- **Avantage / désavantage** : mécanisme de résolution consistant à lancer deux fois un dé du type désigné par le joueur et à ne conserver que le meilleur (avantage) ou le pire (désavantage) résultat.
- **Vue TV** : affichage collectif en lecture seule de la carte, destiné à un écran partagé par l'ensemble des joueurs autour de la table.
- **Shadowcasting** : famille d'algorithmes de calcul de champ de vision sur une grille, tenant compte des obstacles bloquant la ligne de vue.

## Comptes, identité et séances

- **Identifiant lisible** : identifiant public d'un compte au format `#XYZ-1234`, figé à l'inscription, que les MJ saisissent pour inviter. À distinguer de la clé primaire technique.
- **Séance** : rendez-vous de jeu proposé par le MJ sur une partie, à une date et une heure données. Entité `Session` du modèle de données — voir [`planning-et-seances.md`](planning-et-seances.md).
- **Présence** : réponse d'un membre à une séance, parmi présent, peut-être, absent. L'absence de réponse est un quatrième état distinct, jamais confondu avec « absent ».
- **Planning** : vue personnelle regroupant les séances de toutes les parties d'un utilisateur, celles qu'il mène comme celles où il joue.
- **Code de partie** : code partageable permettant de rejoindre une partie sans que le MJ connaisse l'identifiant lisible de l'invité.
- **Lien du mode TV** : lien secret, valable 12 h et propre à une partie, qui permet à un écran sans compte d'afficher la partie en lecture seule ; le MJ peut le copier, le couper, le régénérer et le prolonger.
- **Shell** : interface persistante d'une partie ouverte, dont les onglets sont portés par la barre de partie.
- **Barre de partie** : plan e1 persistant en haut de chaque page d'une partie, qui porte les onglets (libellé toujours visible, teinte propre à chaque onglet) ; elle ne se replie jamais.
- **Carte non publiée** : carte créée ou retouchée par le MJ mais pas encore ouverte aux joueurs.

## Pitch et univers officiels

- **Pitch** : champ texte libre saisi par le MJ à la création de partie, aussi détaillé qu'il le souhaite. C'est l'entrée fournie au service de génération IA pour produire la Bible — à ne pas confondre avec la Bible elle-même, qui est le texte généré. Voir [`parties-et-generation.md`](parties-et-generation.md).
- **Univers officiel** : un des 6 à 8 `Universe` fournis en seed par la plateforme (attribut `officiel: true`), avec un référentiel complet prêt à jouer, copié dans un `Universe` propre à la nouvelle partie à la sélection. Voir [`univers-et-referentiels.md`](univers-et-referentiels.md).

## Modèle de personnage et multivers

> Définitions rédigées à partir de [`univers-et-referentiels.md`](univers-et-referentiels.md) et [`fiche-personnage.md`](fiche-personnage.md).

- **Modificateur de race / de métier** : bonus ou malus entier porté par une race ou un métier sur l'une des 6 caractéristiques fixes, jamais sur une compétence. Une race ou un métier peut en porter plusieurs.
- **Répartition libre** : les 6 points que le joueur distribue entre les caractéristiques, au-dessus des modificateurs de race et de métier.
- **Pool de compétences** (ou pool commun) : liste unique de 20 compétences partagée par tous les univers de la plateforme. C'est là que se choisit la compétence bonus.
- **Compétence raciale / compétence de métier** : compétence propre, en texte libre, portée par une race ou un métier et acquise automatiquement. Distincte du pool.
- **Compétence bonus** : la troisième compétence d'une fiche, choisie par le joueur dans le pool.
- **Origine d'une compétence** : l'étiquette Raciale, Métier ou Bonus affichée à côté de chaque compétence d'une fiche.
- **Univers composé (multivers)** : univers custom construit en piochant races, métiers et armes, élément par élément, dans plusieurs univers officiels.
- **Doublon fusionné / conservé** : dans un univers composé, deux entrées de même nom sont fusionnées si leur contenu mécanique est identique, et conservées telles quelles, sous le même nom, s'il diffère.
- **Badge d'origine** : monogramme de l'univers source (FM, FW, CY, PA, PI, HG, SO, UF) affiché à côté d'un élément pioché dans un autre univers.
- **Livret d'univers / Guide du MJ** : les deux composantes de la Bible — le premier est lisible par les joueurs, le second ne quitte jamais le MJ.
- **Restriction d'objet** : races autorisées et métiers autorisés d'un objet de l'arsenal, chacune pouvant valoir « toutes » / « tous ». Un personnage peut équiper l'objet dès que **sa race ou son métier** est autorisé (règle **OU**) ; « toutes » / « tous » vaut absence de contrainte de ce côté et n'ouvre pas l'objet à soi seule — voir [`armes-et-inventaire.md`](armes-et-inventaire.md).
