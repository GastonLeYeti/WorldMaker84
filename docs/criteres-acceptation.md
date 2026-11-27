# Critères d'acceptation par lot

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Principe

**[TRANCHÉ]** Chaque lot du découpage (voir le découpage en lots, à établir) doit être accompagné d'une **checklist de critères d'acceptation écrite à l'avance**, avant que le lot ne démarre — en complément des tests automatisés (voir [`strategie-tests.md`](strategie-tests.md)), pas à leur place.

La distinction est importante : les tests RSpec vérifient que le code fait ce qu'il est censé faire au niveau technique (une fonction retourne le bon résultat, une route rejette un accès non autorisé). Les critères d'acceptation vérifient qu'un lot livre effectivement la **valeur fonctionnelle** attendue, au niveau où le cahier des charges l'a définie — on peut avoir des tests verts sur du code qui ne répond pas complètement à l'exigence fonctionnelle si la checklist n'a pas été posée en amont.

## Ce que ça implique pour le découpage en lots

**[OBLIGATOIRE]** Chaque lot défini dans le découpage doit inclure sa checklist de critères d'acceptation dès sa rédaction — pas ajoutée après coup une fois le développement commencé. Un lot sans critères d'acceptation écrits n'est pas considéré comme prêt à être développé.

## Critères de conformité à la maquette

L'application étant désormais entièrement maquettée ([`parcours-et-ecrans.md`](parcours-et-ecrans.md)) et son système visuel documenté ([`design-system-worldmaker84.md`](design-system-worldmaker84.md)), chaque lot portant une interface ajoute à sa checklist :

- Les écrans livrés correspondent aux planches de la maquette : mêmes blocs, même hiérarchie, mêmes libellés.
- Les composants viennent du système visuel documenté, sans variante inventée localement (bouton, carte, champ, segmented, badge de statut, ligne de liste).
- **[OBLIGATOIRE]** Les exigences d'accessibilité du système sont respectées : éléments interactifs réels (`button`, `a`, `input` associé à un `label`), nom accessible sur toute commande en icône seule, cibles d'au moins 44 px, contraste du texte d'au moins 4,5:1.
- Les règles métier que la maquette rend visibles le restent : motif écrit d'une suppression bloquée, mention du peuplement partiel accepté, absence de contrôle MJ sur les écrans joueur.
- Une valeur de maquette signalée comme hypothèse (base 10, PV, défense, emplacements d'équipement, bonus d'objet) n'est **pas** reprise comme une règle sans décision écrite du client — voir [`points-ouverts.md`](points-ouverts.md).

## Exemples illustratifs

Pour un lot « brouillard de guerre automatique », une checklist pourrait ressembler à :

- Une case jamais visitée par aucun personnage joueur est bien en état « jamais vue ».
- Une case visitée puis quittée passe en état « grisée » et le reste tant qu'aucun personnage joueur n'y a de nouveau une ligne de vue directe.
- L'état « actuellement visible » reflète l'union de la vision de tous les personnages joueurs connectés, vérifiable avec au moins deux personnages à des positions différentes.
- Le MJ ne subit jamais de brouillard, quelle que soit la position des pions.
- Une attaque de zone sur une case hors champ de vision ne modifie pas l'état visuel de cette case pour les joueurs.

Pour le lot « planning des séances », la checklist complète figure dans [`planning-et-seances.md`](planning-et-seances.md). Elle illustre un point de méthode : les critères les plus utiles portent sur ce qui **ne doit pas** arriver — un joueur qui ne peut pas créer de séance même en forgeant la requête, un lien d'e-mail consommé deux fois qui n'enregistre qu'une réponse, une séance supprimée dont les rappels programmés ne partent jamais.

### Lot « fiche personnage et référentiels »

> Proposition de checklist rédigée à partir du modèle de fiche en vigueur
> ([`univers-et-referentiels.md`](univers-et-referentiels.md), [`fiche-personnage.md`](fiche-personnage.md),
> [`armes-et-inventaire.md`](armes-et-inventaire.md)). À valider avec le client avant le démarrage du lot.

- La valeur finale de chaque caractéristique est égale à base + modificateurs de race + modificateurs de métier + points répartis, pour chaque fiche, y compris après modification de la race ou du métier (selon la règle retenue).
- Une fiche ne peut pas être créée avec plus de 6 points répartis, même en forgeant la requête ; un point réparti ne peut pas être négatif.
- Une fiche porte exactement trois compétences : raciale, de métier, bonus ; la compétence bonus appartient au pool global.
- Un modificateur de race ou de métier ne peut pas porter sur autre chose que l'une des 6 caractéristiques fixes.
- Un personnage dont **ni la race ni le métier** ne figurent dans les listes autorisées d'un objet ne peut pas l'équiper, même en forgeant la requête, et l'objet n'apparaît pas comme équipable sur sa fiche ; un personnage dont **l'une des deux** conditions est remplie le peut.
- Un objet ouvert à « toutes les races » mais réservé à quatre métiers n'est équipable que par ces quatre métiers : l'option « toutes / tous » n'ouvre jamais l'objet à elle seule.
- Modifier une race copiée depuis un univers officiel ne modifie ni le seed officiel, ni un autre univers issu du même seed.
- Dans un univers composé, deux éléments de même nom et de contenu identique ne produisent qu'une entrée ; de contenu différent, deux entrées.
- Un MJ ne voit jamais, dans l'usage d'une compétence du pool, de fiche appartenant à une table dont il n'est pas membre.
- La suppression d'une race, d'un métier ou d'un objet utilisé par une fiche est refusée côté serveur, et l'interface l'annonce avant le clic.
