# Planning des séances et notifications par e-mail

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

> Cette fonctionnalité **n'existait pas dans le cahier des charges initial** : elle est arrivée en constatant qu'une
> maquette affichait une « prochaine session » sans qu'aucun mécanisme ne permette de la créer. Elle constitue un
> **lot à part entière** et doit être chiffrée comme tel.
>
> La rédaction de ce document a été produite à partir de la demande du
> client et des maquettes.

## Intention

Organiser les séances d'une campagne est aujourd'hui fait hors de l'outil (messagerie de groupe, agenda partagé).
L'objectif est de ramener cette coordination dans l'application, là où vivent déjà la partie et ses membres :

- le MJ propose une date sur une partie qu'il mène ;
- chaque joueur de cette partie confirme ou non sa présence ;
- un e-mail prévient les joueurs à la proposition, puis relance ceux qui n'ont pas répondu ;
- chaque utilisateur dispose d'une vue unique de ses séances, **toutes parties confondues**, celles qu'il mène
  comme celles où il joue.

## Règles fonctionnelles

### Proposer une séance

- **[OBLIGATOIRE]** Seul le MJ d'une `Party` peut y proposer une séance. Un joueur ne peut ni en créer, ni en
  modifier, ni en supprimer une.
- Une séance porte : une date, une heure de début, une durée indicative, un lieu et un message libre à la partie.
- Le lieu est un choix parmi trois valeurs — **en ligne**, **chez le MJ**, **autre lieu** (avec texte libre).
  Aucune intégration de visioconférence n'est prévue (voir [`hors-perimetre.md`](hors-perimetre.md)).
- Une séance peut être proposée sur une partie quel que soit son statut de génération : une partie « en génération »
  peut déjà avoir une date.
- Le MJ peut modifier, reporter ou annuler une séance qu'il a proposée ; l'annulation et le report suivent la même règle d'envoi que la proposition (catégorie « notification de séances »). Toute modification de date ou d'heure **réinitialise
  les réponses**, celle du MJ comprise, et déclenche un nouvel envoi.
- **[DIFFÉRÉ]** Séances récurrentes (« tous les deuxièmes samedis »), repoussées après la V1 : elles changent la
  modélisation (série d'occurrences, exceptions, modification d'une occurrence contre toute la série). **[TRANCHÉ]** En
  V1, le MJ propose chaque séance — voir [`points-ouverts.md`](points-ouverts.md).

### Répondre à une séance

- Chaque membre joueur de la partie répond par l'une de trois valeurs : **présent**, **peut-être**, **absent**.
  L'absence de réponse est un quatrième état distinct, jamais confondu avec « absent ».
- Un joueur peut changer sa réponse tant que la séance n'a pas eu lieu. Après une réponse donnée depuis un lien
  d'e-mail, le changement se fait **depuis l'application** : le jeton du lien suivi est consommé et n'enregistre
  qu'une seule réponse.
- **[TRANCHÉ]** Chaque membre de la partie, MJ et joueurs, voit l'ensemble de qui a répondu quoi : le détail
  nominatif (pseudo, identifiant lisible, état de réponse) et le décompte (« 3 présents sur 6 ») sont servis au MJ
  comme aux joueurs. Jamais d'adresse e-mail.
- **[OBLIGATOIRE]** Dès qu'une réponse est enregistrée (depuis l'application ou par lien d'e-mail), le serveur
  diffuse à la partie, et à elle seule, le décompte mis à jour et le détail nominatif (pseudo et état de chaque
  membre, MJ en tête), calculés avec la règle de la lecture serveur du Planning. Rien n'est diffusé si rien n'a
  été écrit (séance commencée, statut invalide, requête refusée, écriture annulée). Le canal est en diffusion
  seule : une réponse ne s'enregistre jamais par WebSocket.
- **[OBLIGATOIRE]** Le MJ répond pour lui-même comme un joueur : **présent**, **peut-être** ou **absent**, tant que
  la séance n'a pas commencé. Sans réponse enregistrée, il est **présent par défaut**, jamais « sans réponse » : c'est
  lui qui planifie. Son état figure dans le détail nominatif et dans le décompte lus par toute la partie. Personne ne
  répond à sa place : une requête qui désigne son appartenance est refusée sans rien enregistrer.
- **[TRANCHÉ]** Quand le MJ se déclare absent, l'interface lui propose d'annuler la séance. S'il l'annule, elle est
  supprimée et l'e-mail d'annulation part aux joueurs. S'il ferme la proposition sans choisir, rien n'est enregistré. Sinon la séance est maintenue et son absence est visible de la
  partie, comme celle d'un joueur. À elle seule, sa réponse n'annule
  pas la séance, ne la modifie pas et n'envoie aucun e-mail.
- **[TRANCHÉ]** Quand la date ou l'heure d'une séance change, le MJ redevient présent par défaut et les joueurs
  repassent à « sans réponse ».

### Notifications par e-mail

- Un e-mail part à chaque joueur de la partie à la proposition d'une séance, et à chaque modification de date.
- **Annulation** : quand le MJ supprime une séance à venir, un e-mail d'annulation part à chaque joueur de la
  partie (jamais au MJ) qui n'a pas désactivé la catégorie « notification de séances ». Il indique le nom de la
  partie, la date, l'heure et le lieu de la séance annulée, figés au moment de la suppression, et ne contient
  **aucun lien de réponse**. Supprimer une séance dont l'heure de début est passée n'envoie rien. Des suppressions simultanées de la même
  séance n'envoient qu'un e-mail par joueur : les e-mails partent de la seule demande qui supprime la séance, une
  fois la suppression validée ; les autres reçoivent la réponse d'une séance introuvable (404).
- Une relance automatique part à ceux qui n'ont pas répondu, **48 h avant** la séance. Ce délai est un réglage
  du MJ posé à la proposition (activé par défaut) ; il peut être activé ensuite, jamais désactivé. Elle relève de la catégorie de notification **« relance »** : un joueur qui l'a désactivée ne la reçoit pas.
  Elle vise les joueurs sans réponse. **[TRANCHÉ]** Le MJ ne reçoit pas de relance : il voit le décompte des réponses sur le planning.
- Un rappel part à tous les participants, MJ compris, **24 h avant** la séance, selon le réglage « rappel 24 h »
  de chacun.
- **[OBLIGATOIRE]** L'e-mail contient **deux** liens de réponse directe (« Je serai là » / « Je ne peux pas »)
  qui enregistrent la réponse **sans exiger de connexion** — voir les contraintes de sécurité ci-dessous.
  L'e-mail n'offre que ces deux réponses : la valeur **« peut-être » n'est accessible que dans l'application**.
- **[OBLIGATOIRE]** Chaque envoi (proposition, modification de date, relance, rappel) porte un **nouveau jeton** ;
  un jeton donné n'enregistre qu'une seule réponse. Un membre qui veut revenir sur sa réponse le fait depuis
  l'application, ou depuis le lien d'un envoi ultérieur.
- Chaque utilisateur règle ses notifications depuis son profil, indépendamment par catégorie :
  **notification de séances** (séance proposée, annulée ou reportée sur une de mes parties), rappel 24 h avant,
  réponse d'un joueur à une séance que je propose, invitation à rejoindre une partie, relance des séances sans réponse.
- **[TRANCHÉ]** L'e-mail « réponse d'un joueur » prévient le MJ (seul destinataire) à chaque réponse
  effectivement enregistrée ou modifiée, depuis l'application comme depuis un lien d'e-mail ; il n'en part aucun
  si le statut est inchangé, si la réponse est celle du MJ lui-même, ou si rien n'a été écrit. Envoyé en
  asynchrone après validation de la réponse en base, depuis l'adresse de service et sans `Reply-To`, il indique le
  pseudo du joueur, sa réponse, la date (en UTC) et le lieu, sans adresse e-mail, lien de réponse ni jeton.
- **[OBLIGATOIRE]** La **fermeture d'une partie** envoie toujours un e-mail aux joueurs, quels que soient leurs
  réglages : ils doivent savoir que leur MJ a clôturé la partie (voir [`parties-et-generation.md`](parties-et-generation.md)
  § Fermeture d'une partie). Cet e-mail n'est pas désactivable.
- **[OBLIGATOIRE]** L'adresse e-mail d'un compte n'est **jamais** communiquée aux autres membres d'une partie,
  ni affichée dans l'interface : les membres se voient par leur pseudo et leur identifiant lisible. Les envois
  partent d'une adresse de service de la plateforme.

## Sécurité propre à cette fonctionnalité

Ces règles complètent [`securite.md`](securite.md) et sont **impératives**.

- **[OBLIGATOIRE]** Un lien de réponse contenu dans un e-mail porte un **jeton signé, à usage unique, à portée
  strictement limitée** : il autorise uniquement l'enregistrement d'une réponse de présence, pour une séance et
  un membre donnés. Il n'ouvre aucune session, ne donne accès à aucune autre ressource de la partie, et expire
  au plus tard à l'heure de la séance.
- **[OBLIGATOIRE]** Chaque envoi d'e-mail émet un jeton distinct ; consommer un jeton n'invalide pas les jetons
  des envois suivants, mais un jeton déjà consommé ne permet plus d'enregistrer de réponse.
- **[OBLIGATOIRE]** La consommation d'un jeton de réponse ne doit pas révéler l'existence d'autres parties, ni
  l'adresse e-mail ou l'identité des autres membres.
- **[OBLIGATOIRE]** Les envois d'e-mails sont soumis à une limitation de débit par partie et par utilisateur,
  pour qu'un MJ ne puisse pas transformer la fonctionnalité de relance en outil de harcèlement ou d'envoi en masse.

## Fuseaux horaires

- **[OBLIGATOIRE]** Les dates et heures de séance sont stockées en UTC et affichées dans le fuseau horaire de
  chaque utilisateur. Une partie dont les membres ne sont pas dans le même pays doit afficher la
  bonne heure locale à chacun.
- **[TRANCHÉ]** Le fuseau est **stocké sur le compte** : initialisé à l'inscription depuis le navigateur, modifiable dans le Profil. Les heures de séance restent stockées en UTC (`GameSession` ne stocke aucun fuseau). Chaque compte voit les heures dans son propre fuseau, avec l'abréviation de la ville (« 20:30, Paris »).
  Aucun fuseau de partie (celui du MJ) n'est affiché.

## Modèle de données

Deux entités nouvelles, plus un réglage rattaché au compte — voir [`architecture.md`](architecture.md).

| Entité | Rôle | Relations principales |
|---|---|---|
| `GameSession` | Une séance proposée sur une partie : début en UTC (`starts_at`), durée indicative en minutes (`duration_minutes`, strictement positive), lieu (`location` : `online` « en ligne », `at_gm_home` « chez le MJ », `other` « autre lieu »), précision du lieu (`location_details`, texte libre **obligatoire pour « autre lieu » et interdit pour les deux autres**), message libre à la partie, réglage de relance du MJ (`follow_up_enabled`, **activé par défaut** : relance des non-répondants 48 h avant), auteur. Les e-mails de séance affichent l'heure dans le fuseau du compte destinataire. Une séance existe quel que soit le statut de génération de la partie | `belongs_to :party` ; `belongs_to :author` (`User`, **le MJ de la partie** : validation) ; `has_many :attendances` (`GameSessionAttendance`) |
| `GameSessionAttendance` | Réponse de présence d'un membre à une séance : `status` `present` « présent », `maybe` « peut-être » ou `absent` « absent ». **L'absence d'enregistrement vaut « sans réponse » pour un joueur**, quatrième état jamais confondu avec « absent », **et « présent » pour le MJ** (`GameSession#response_status_of(appartenance)` renvoie la réponse enregistrée ou `nil`, `GameSession#shown_status_of(appartenance)` l'état lu par la partie) | `belongs_to :game_session, :party_membership` (le membre appartient à la partie de la séance : validation) ; une seule réponse par séance et par membre (index unique) ; supprimées avec leur séance |
| `NotificationPreference` | Réglage d'envoi d'e-mails d'un compte pour une catégorie : `sessions` « notification de séances » (séance proposée, annulée ou reportée), `reminder_24h` « rappel 24 h avant », `player_response` « réponse d'un joueur », `invitation` « invitation », `follow_up` « relance » (relance automatique 48 h avant) ; `enabled` | `belongs_to :user` ; un réglage par compte et par catégorie (index unique) |

- **[TRANCHÉ]** Les cinq catégories de notification sont **activées par défaut** : un compte sans réglage
  enregistré pour une catégorie la reçoit (`User#notification_enabled?`) ; c'est à l'utilisateur de désactiver
  celles qu'il ne veut pas, chacune indépendamment des autres.
- Les listes fermées (lieu, statut de réponse, catégorie) et la règle de la précision du lieu sont vérifiées
  par le modèle **et** par une contrainte `CHECK` en base ; l'unicité des réponses et des réglages par un index
  unique.
- L'entité se nomme `GameSession` (et non `Session`, qui entre en collision avec la session HTTP de Rails),
  dans tout le code.

## Écrans concernés

Voir [`parcours-et-ecrans.md`](parcours-et-ecrans.md) pour l'inventaire complet.

| Écran | Rôle | Contenu |
|---|---|---|
| **Planning** | Connecté | Page à part, hors partie : calendrier mensuel de toutes les parties et liste des séances à venir, avec réponse directe, décompte et détail nominatif sur chacune ; sur celles que l'on mène, réponse du MJ (présent par défaut) et proposition d'annuler s'il se déclare absent |
| **Proposer une séance** | MJ | Popup depuis le planning ou l'onglet Partie : partie, date, heure, durée, lieu, message, réglages d'envoi, aperçu de l'e-mail |
| **Onglet Partie (MJ)** | MJ | Carte « Séances » : prochaine séance, réponse du MJ, détail des réponses par joueur, relance, proposition |
| **Onglet Partie (joueur)** | Joueur | Bloc « Prochaine séance » : la première séance à venir de la partie, son auteur, réponse du joueur, décompte et détail nominatif des réponses de la partie, MJ compris ; lien vers le Planning. La date et l'heure sont celles du fuseau du navigateur, comme sur le Planning |
| **Tableau de bord** | Connecté | Bandeau d'appel à l'action quand une réponse est attendue |
| **Profil** | Connecté | Réglages de notifications par e-mail |

## Impacts techniques à chiffrer

Cette fonctionnalité n'est pas additive au sens de [`hors-perimetre.md`](hors-perimetre.md) : elle ajoute une
brique d'infrastructure qui n'existe pas encore dans l'application.

1. **Envoi d'e-mails transactionnels** : ActionMailer, plus un fournisseur d'envoi (service tiers) à choisir,
   avec configuration SPF/DKIM du domaine. Aucun e-mail n'est prévu ailleurs dans le cahier des charges actuel —
   c'est donc une première.
2. **Ordonnancement dans le temps** : les relances à 48 h et les rappels à 24 h supposent des jobs **programmés**,
   pas seulement mis en file. `GameSessionReminderJob` est programmé (`wait_until`) à D − 48 h (relance, si le
   réglage de la séance est activé) et D − 24 h (rappel) à la proposition et à chaque changement d'heure de début,
   dans la file persistante de Solid Queue. Le job porte le début visé : une séance supprimée, déplacée ou déjà
   commencée le rend sans effet, sans erreur. Les destinataires sont choisis à l'exécution : non-répondants
   ayant gardé la catégorie « relance » pour la relance (joueurs seulement), participants, MJ compris, ayant gardé
   la catégorie « rappel 24 h » pour le rappel. Aucun job n'est programmé pour une échéance déjà passée.
3. **Jetons de réponse signés** hors session authentifiée (voir plus haut).
4. **Fuseaux horaires** dans le stockage et l'affichage.
5. **Limitation de débit** des envois.

## Critères d'acceptation du lot

- Un joueur ne peut pas créer, modifier ni supprimer une séance, y compris en forgeant la requête.
- Une séance dont la date ou l'heure change repasse les joueurs à « sans réponse » et le MJ à « présent », et
  redéclenche l'envoi.
- Un lien de réponse d'e-mail consommé deux fois n'enregistre la réponse qu'une fois et ne donne aucun autre accès.
- Deux envois successifs pour la même séance portent deux jetons distincts ; le jeton du dernier envoi fonctionne
  alors même que celui du précédent a déjà été consommé.
- Un membre ayant répondu depuis un e-mail peut changer sa réponse depuis l'application, et l'e-mail ne propose
  que « Je serai là » et « Je ne peux pas » — la valeur « peut-être » n'est proposée que dans l'application.
- Un lien de réponse n'ouvre aucune session : après l'avoir suivi, l'utilisateur reste non authentifié.
- Supprimer une séance annule les rappels programmés qui lui étaient rattachés — aucun e-mail ne part après coup.
- Un utilisateur ayant désactivé une catégorie de notification ne reçoit aucun e-mail de cette catégorie.
- Deux membres dans des fuseaux différents voient chacun l'heure locale correcte pour la même séance.
- L'adresse e-mail d'un membre n'apparaît nulle part dans l'interface ni dans les réponses d'API reçues par les autres membres.
