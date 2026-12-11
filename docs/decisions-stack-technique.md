# WorldMaker84 — Stack technique et décisions d'architecture (ADR)

> **Statut** : proposition, en attente de validation par la cliente, à l'exception des décisions marquées
> **[TRANCHÉ]** : ADR-01 (Ruby 4.0 et Rails 8.1), la version de PostgreSQL (17) d'ADR-03, ADR-09 (île React),
> ADR-19 (tests, CI et fusion), et les parties marquées [TRANCHÉ] d'ADR-10 (authentification) et d'ADR-18
> (nommage des bases).
> Document rédigé à partir de l'intégralité des documents du projet
> (`CAHIER_DES_CHARGES.md` et ses annexes, maquette décrite dans `parcours-et-ecrans.md` et
> `design-system-worldmaker84.md`) et d'une vérification web des versions et services au 24/09/2026 (sources en fin
> de document).
>
> **Portée** : ce document tranche les choix **techniques** laissés « à la charge du prestataire » par le cahier des
> charges. Il ne tranche **aucun** point fonctionnel listé dans `points-ouverts.md`, sauf quand ce point est
> explicitement qualifié de choix technique (persistance Action Cable entre onglets, critère de fusion automatique).
> Quand une décision technique suppose une hypothèse fonctionnelle, elle est marquée **[HYPOTHÈSE À VALIDER]**.

---

## 0. Synthèse en une page

| Couche | Choix | Version / offre | Statut vs `architecture.md` |
|---|---|---|---|
| Langage | Ruby | 4.0.x (4.0.10) | Précisé |
| Framework | Ruby on Rails, monolithe | 8.1.x (8.1.4 au 24/09/2026) | Confirmé |
| Serveur HTTP | Puma + Thruster (compression, cache d'assets, X-Sendfile) | défaut Rails 8 | Précisé |
| Temps réel | Action Cable + **Solid Cable** (adaptateur PostgreSQL, sans Redis) | défaut Rails 8 | Précisé |
| Jobs & planification | **Solid Queue**, exécuté **dans le process Puma** | défaut Rails 8 | Précisé |
| Cache & rate limiting | **Solid Cache** + `rate_limit` natif des contrôleurs | défaut Rails 8 | Ajout |
| Base de données | PostgreSQL **sur la VM** (accessoire Kamal), 1 instance, 4 bases logiques, sauvegardes doublées | 17 | Précisé |
| Rendu serveur | Hotwire (Turbo 8 + Stimulus) + **ViewComponent** + **Lookbook** | — | Complété |
| CSS | CSS natif à tokens (custom properties, `@layer`), **pas de Tailwind** | — | Ajout |
| Île carte & dés | React 19 en **JSX** + react-konva + three.js + cannon-es + Zustand, bundlé par **Vite** (`vite_rails`) | — | Complété |
| Authentification | Devise (confirmable, recoverable, lockable) | — | Confirmé |
| Autorisation | **Pundit**, vérification forcée par `after_action` | — | Ajout |
| Génération IA | Port interne `NarrativeGenerator` + adaptateur **RubyLLM** (sortie structurée JSON) | fournisseur différé | Précisé |
| E-mail | ActionMailer + **Brevo** (SMTP, offre gratuite 300 e-mails/jour) | 0 € | Proposition — choix du fournisseur **[DIFFÉRÉ]** à la fin de la bêta (ADR-14) |
| Fichiers & sauvegardes | Active Storage + **Cloudflare R2** (S3, 10 Go gratuits, sortie gratuite) | 0 € | Ajout |
| Hébergement | **OVHcloud VPS-1** (2 vCores, 4 Go, 40 Go NVMe, France, sauvegarde quotidienne incluse) — repli sans engagement : Hetzner CX23 | ≈ 4,57 €/mois TTC (engagement 12 mois) | Proposition (§6) — choix de l'hébergement **[DIFFÉRÉ]** à la fin de la bêta (ADR-17) |
| Déploiement | **Kamal 2** (Docker, kamal-proxy, TLS Let's Encrypt), registre GHCR | — | Proposition, sans hôte cible : aucun déploiement tant que l'hébergement, **[DIFFÉRÉ]** à la fin de la bêta, n'est pas choisi |
| Tests | RSpec, FactoryBot, Capybara + Playwright, Vitest | — | Complété |
| Qualité / CI | GitHub Actions : RuboCop, Brakeman, bundler-audit, ESLint, RSpec, Vitest | — | Ajout |
| Observabilité | Sentry (région UE), Mission Control – Jobs, sonde de disponibilité externe | — | Ajout |

**Les trois décisions qui structurent tout le reste :**

1. **Le WebSocket ne fait que descendre.** Toutes les mutations (déplacer un pion, lancer un dé, éditer la carte)
   passent par des requêtes HTTP protégées par CSRF et autorisées par Pundit ; Action Cable ne sert qu'à diffuser
   l'état. → ADR-07
2. **Trois audiences, pas douze vues.** Le brouillard étant une vue *unifiée* (union de la vision des joueurs
   connectés), joueurs et TV reçoivent strictement le même flux « table ». Le serveur calcule une projection MJ et une
   projection table par événement, plus un flux personnel par utilisateur. → ADR-05
3. **Un seul serveur, deux conteneurs.** Puma sert HTTP, Action Cable et exécute Solid Queue ; PostgreSQL, sur la
   même VM, porte données, file de jobs, messages temps réel et cache. Deux composants à exploiter, pas cinq. → ADR-02, ADR-17

---

## 1. Ce que je remets en cause dans les décisions existantes

Vous m'avez demandé de ne pas être systématiquement d'accord. Voici les points où je m'écarte de ce qui est acté,
avec la raison.

| # | Acté aujourd'hui | Ce que je propose | Pourquoi |
|---|---|---|---|
| R1 | Docker « différé à la fin de la V1.0.0 » (`environnement-dev.md`) | **Déployer en production dès la phase 0** (squelette « hello world » authentifié), avec Kamal | Un déploiement découvert en fin de projet concentre tous les risques (TLS, WebSocket derrière proxy, e-mails SPF/DKIM, fuseaux, secrets) au pire moment. Rails 8 génère déjà le `Dockerfile` ; le coût marginal est faible. Docker **reste absent du développement local**, conformément à la décision worktrees. Le choix de l'hébergement étant **[DIFFÉRÉ]** à la fin de la bêta, ce premier déploiement attend ce choix |
| R2 | Temps réel bidirectionnel (« Client → Serveur : émet un événement de déplacement », flux 2 et 3) | Mutations en **HTTP**, WebSocket en **réception seule** | Une seule chaîne d'autorisation (Pundit) et de CSRF, testable en request specs ; la TV est en lecture seule par construction (son canal n'expose aucune action) ; pas de second protocole d'erreur à maintenir. Surcoût de latence : quelques dizaines de ms, imperceptible pour un jeu au tour par tour |
| R3 | « Diffuse un état différent par destinataire » (flux 2, étape 4) | **Deux projections par événement** (MJ, table) + flux personnel | La règle d'union rend les vues joueur identiques entre elles et identiques à la TV. Calculer 12 vues serait du travail inutile et une source de divergences |
| R4 | Code d'appairage TV court de type `7QR2` (maquette) | **Sans objet** : le mode TV s'ouvre par un lien secret d'au moins 32 caractères, sans code ni page d'appairage (**[TRANCHÉ]**, ADR-12) | Un lien long et aléatoire n'est pas attaquable par force brute ; le partage du lien à distance est voulu |
| R5 | Heure affichée « dans le fuseau du navigateur » (`planning-et-seances.md`) | **Fuseau stocké sur le compte** (initialisé à l'inscription depuis le navigateur, modifiable au Profil ; **[TRANCHÉ]**), heures stockées en UTC | Les e-mails de rappel sont rendus côté serveur, sans navigateur : sans fuseau persisté, un rappel « samedi 20 h » serait écrit en UTC |
| R6 | Isolation par worktree = « nom de base dérivé de la branche » | Dériver **aussi les ports** (Rails, Vite) du worktree | Deux worktrees en parallèle entrent sinon en collision sur `:3000` et `:3036` avant même d'atteindre la base |
| R7 | Shell en Turbo Frames, question ouverte de la reconnexion Action Cable | **Le client se reconnecte au canal à chaque changement d'onglet** ; le HUD affiche un indicateur discret « Reconnexion… » au-delà d'une seconde sans connexion (**[TRANCHÉ]**, [`parcours-et-ecrans.md`](parcours-et-ecrans.md)) | Le shell navigue par Turbo Frames sans garder la carte montée en arrière-plan ; l'indicateur rend visible une reconnexion plus longue que prévu |

---

## 2. Schémas d'architecture

Un rendu graphique autonome du schéma serveur est fourni à part (`architecture-serveur.svg`). Les schémas Mermaid
ci-dessous se rendent directement dans GitHub.

### 2.1 Architecture serveur et hébergement

```mermaid
flowchart LR
    subgraph Clients
        MJ["Navigateur MJ<br/>desktop 1440"]
        J["Navigateurs joueurs ×10<br/>tablette 1024"]
        TV["Écran TV<br/>lien secret"]
    end

    DNS["DNS worldmaker84.app"]

    subgraph OVH["OVHcloud — VPS en France"]
        subgraph VM["VPS-1 (2 vCores · 4 Go) — Docker, déployé par Kamal 2 · pare-feu réseau OVH"]
            KP["kamal-proxy<br/>TLS Let's Encrypt<br/>déploiement sans coupure"]
            subgraph APP["Conteneur « web » (image unique)"]
                TH["Thruster<br/>gzip · cache assets"]
                PUMA["Puma<br/>HTTP + Action Cable"]
                SQ["Solid Queue<br/>(plugin Puma)<br/>workers + dispatcher + recurring"]
            end
            subgraph PG["Conteneur PostgreSQL 17 (accessoire Kamal, port non publié)"]
                DB1[("primary<br/>données métier")]
                DB2[("queue<br/>Solid Queue")]
                DB3[("cable<br/>Solid Cable")]
                DB4[("cache<br/>Solid Cache")]
            end
        end
        BK["Sauvegarde quotidienne<br/>du VPS (incluse)"]
    end

    subgraph EXT["Services externes"]
        LLM["Fournisseur IA<br/>(via RubyLLM, différé)"]
        R2[("Cloudflare R2<br/>Active Storage · pg_dump")]
        MAIL["Brevo<br/>SMTP · SPF/DKIM/DMARC"]
        SEN["Sentry (UE)"]
        GH["GitHub<br/>Actions + GHCR"]
        UP["Sonde de disponibilité"]
    end

    MJ & J & TV -- "HTTPS + WSS" --> DNS --> KP --> TH --> PUMA
    PUMA <--> DB1
    PUMA -- "broadcast" --> DB3
    DB3 -- "polling 50 ms" --> PUMA
    PUMA -- "enqueue" --> DB2
    SQ <--> DB2
    SQ --> DB1
    SQ --> MAIL
    SQ --> LLM
    PUMA --> R2
    SQ -- "pg_dump quotidien" --> R2
    VM -.-> BK
    PUMA & SQ -. erreurs .-> SEN
    GH -- "kamal deploy<br/>(image GHCR)" --> VM
    UP -. "GET /up" .-> KP
```

### 2.2 Architecture applicative (dans le monolithe)

```mermaid
flowchart TB
    subgraph Front["Navigateur"]
        HW["Pages Hotwire<br/>Turbo Frames / Streams<br/>ViewComponent"]
        ISL["Île React permanente<br/>Carte (react-konva) · Popup Dés (three.js)<br/>store Zustand"]
    end

    subgraph Edge["Entrées HTTP / WS"]
        CTRL["Contrôleurs Rails<br/>CSRF · rate_limit · Pundit"]
        CH["Canaux Action Cable<br/>PartyGmChannel · PartyTableChannel · UserChannel<br/>(réception seule)"]
    end

    subgraph App["Couche application"]
        CMD["Commandes<br/>MoveToken · RollDice · StartCombat · EquipItem<br/>ProposeGameSession · CopyUniverse …"]
        PROJ["Projections<br/>GmProjection · TableProjection · PersonalProjection"]
        BC["Broadcaster<br/>séquence par partie"]
        JOBS["Jobs Solid Queue<br/>GeneratePartyJob · SendReminderJob · DumpDatabaseJob"]
    end

    subgraph Domain["Domaine pur (Ruby, sans Rails)"]
        RULES["Rules<br/>d20 · avantage · modificateurs · stats de fiche"]
        FOG["Fog<br/>shadowcasting symétrique · 3 états · union"]
        COMBAT["Combat<br/>initiative · économie d'actions · portée ciblée/zone"]
        MAPGEN["MapGen<br/>génération procédurale à graine"]
        EQUIP["Equipment<br/>règle d'accès OU"]
    end

    subgraph Ports["Ports vers l'extérieur"]
        NG["NarrativeGenerator<br/>(adaptateur RubyLLM / Fake en test)"]
        RNG["Rng<br/>(SecureRandom / graine en test)"]
        MAIL["Mailers"]
    end

    MODELS[("Modèles ActiveRecord<br/>+ PostgreSQL")]

    HW -- "GET / POST (Turbo)" --> CTRL
    ISL -- "POST JSON + jeton CSRF" --> CTRL
    CTRL --> CMD
    CMD --> Domain
    CMD --> MODELS
    CMD --> BC
    BC --> PROJ --> CH
    CH -- "état + deltas numérotés" --> ISL
    CH -- "Turbo Streams" --> HW
    JOBS --> CMD
    JOBS --> NG
    JOBS --> MAIL
    Domain --> RNG
```

### 2.3 Séquence de référence : déplacement d'un pion

```mermaid
sequenceDiagram
    autonumber
    participant J as Joueur (île React)
    participant C as MovesController
    participant P as Pundit (TokenPolicy)
    participant M as Commands::MoveToken
    participant F as Domain::Fog
    participant DB as PostgreSQL
    participant B as Broadcaster
    participant GM as Flux MJ
    participant T as Flux table (joueurs + TV)

    J->>C: POST /parties/:id/moves {token_id, x, y} + X-CSRF-Token
    C->>P: authorize(token, :move?) — pion ∈ partie ∧ (MJ ∨ propriétaire)
    P-->>C: ok / 404
    C->>M: call(party, token, cible, acteur)
    M->>DB: SELECT … FOR UPDATE (map_state) — sérialise les coups concurrents
    M->>M: case atteignable ? (obstacles, mouvement restant en combat)
    M->>F: visible = ⋃ FOV(pions joueurs connectés)
    F-->>M: bitset visible
    M->>DB: position + explored |= visible, seq += 1 (même transaction)
    M->>B: après commit
    B->>GM: GmProjection (tout, sans brouillard)
    B->>T: TableProjection (cases visibles/explorées, pions visibles uniquement)
    C-->>J: 204 (l'état arrive par le flux table, comme pour tout le monde)
```

---

## 3. Décisions (ADR)

Format de chaque décision : **Contexte → Décision → Alternatives écartées → Conséquences**.

### ADR-01 — Ruby 4.0 et Rails 8.1, en monolithe **[TRANCHÉ]**

- **Contexte** : monolithe déjà acté ; projet démarrant fin 2026, maintenu par une personne.
- **Décision** : Ruby **4.0.x** (dernière : 4.0.10) et Rails **8.1.x** (dernière : 8.1.4, 24/09/2026),
  versions épinglées dans `.ruby-version` et `Gemfile.lock`. Montées de version par Dependabot (rythme : ADR-20).
- **Alternatives écartées** : Ruby 3.4 (branche encore maintenue, mais démarrer sur la branche précédente, c'est
  programmer une migration pendant la V1) ; séparation API + SPA (double modèle d'autorisation, double déploiement,
  contraire à l'exigence de maintenabilité solo).
- **Conséquences** : **premier ticket d'infra = vérifier en CI la compatibilité Ruby 4.0 des gems retenues** (Devise,
  Pundit, ViewComponent, vite_rails, RubyLLM). Repli documenté : Ruby 3.4 si une gem bloque, sans autre impact.

### ADR-02 — Un seul conteneur applicatif : Puma + Action Cable + Solid Queue

- **Contexte** : charge attendue très faible (quelques tables de ≤ 12 connexions), exigence « peu de composants ».
- **Décision** : un conteneur `web` unique. Puma sert HTTP **et** Action Cable (même process, déjà le cas en dev) et
  charge le plugin Solid Queue (`SOLID_QUEUE_IN_PUMA=true`, prévu par le `puma.rb` de Rails 8). Thruster en frontal.
- **Alternatives écartées** : process `jobs` séparé dès le départ (utile seulement si les jobs IA dégradent la
  latence HTTP — mesurable, réversible par un simple rôle Kamal supplémentaire) ; serveur AnyCable (performant, mais
  un composant de plus, inutile à cette échelle).
- **Conséquences** : les jobs longs (génération IA, 1–3 min d'appel réseau) occupent un thread d'I/O, pas du CPU.
  Critère de bascule écrit à l'avance : si p95 HTTP > 300 ms pendant une génération, on sépare le rôle `jobs` dans
  `deploy.yml` (une ligne).

### ADR-03 — PostgreSQL sur la VM, une instance, quatre bases logiques

- **Contexte** : les rappels de séance doivent survivre aux redéploiements (file persistante) ; les sauvegardes sont
  le premier point de défaillance d'un projet solo ; **budget à minimiser** (demande de la cliente).
- **Version [TRANCHÉ]** : PostgreSQL **17**, en développement comme en production. Le reste de cet ADR (accessoire
  Kamal, sauvegardes) reste une proposition.
- **Décision** : PostgreSQL 17 en **accessoire Kamal** sur le VPS, volume Docker persistant, hébergeant les quatre bases
  de la configuration multi-base de Rails 8 : `primary`, `queue`, `cable`, `cache`. Sauvegardes à trois niveaux :
  1. `DumpDatabaseJob` **quotidien** (tâche récurrente Solid Queue) : `pg_dump` compressé et chiffré vers
     Cloudflare R2, rétention 30 jours → perte maximale de données (RPO) : 24 h ;
  2. sauvegarde quotidienne du VPS incluse chez OVHcloud (image disque, utile pour reconstruire la machine, pas
     comme sauvegarde de base cohérente) ;
  3. **test de restauration** mensuel, inscrit au runbook — une sauvegarde jamais restaurée n'est pas une sauvegarde.
- **Garde-fou sécurité** : le port 5432 n'est **jamais publié** (`port` absent de l'accessoire, accès par le réseau
  Docker interne `kamal`), et le pare-feu réseau de l'hébergeur (appliqué hors de la VM, donc insensible aux règles
  iptables de Docker) n'ouvre que 22, 80 et 443.
- **Alternatives écartées** : PostgreSQL managé (Scaleway ≈ 11 €/mois, Lightsail ≈ 15 $/mois, Render 7 $/mois avec
  1 Go) — c'était le choix de la version précédente, abandonné pour le coût ; il reste la **porte de sortie** dès que
  l'usage le justifie (un `pg_dump`/`pg_restore` suffit). PostgreSQL « serverless » gratuit (Neon, Supabase) :
  **incompatible** avec Solid Queue et Solid Cable, qui interrogent la base en continu (toutes les 50 ms pour le
  temps réel) et empêchent la mise en veille sur laquelle reposent ces offres gratuites.
- **Conséquences** : vous êtes l'administratrice de la base (mises à jour mineures par redéploiement de l'accessoire,
  surveillance de l'espace disque). Clés primaires `bigint` ; contraintes d'intégrité **en base** (FK
  `ON DELETE RESTRICT` sur les références depuis `characters` et `inventory_items`, `CHECK` sur les modificateurs) en
  plus des validations Rails — la règle « suppression bloquée si utilisée » est ainsi garantie même en cas de bug
  applicatif.

### ADR-04 — Temps réel : Action Cable sur Solid Cable

- **Contexte** : « instantané perçu » pour déplacements et dés, ≤ 12 connexions par partie.
- **Décision** : Solid Cable avec `polling_interval` ramené de 0,1 s (défaut) à **0,05 s**. Chaque message diffusé
  porte un **numéro de séquence par partie** ; le client qui détecte un trou (ou qui se reconnecte) redemande un
  instantané complet via `GET /parties/:id/state`. Présence des joueurs connectés tenue en base
  (`party_presences`, battement de cœur 30 s, purge par tâche récurrente) — elle est **fonctionnellement
  nécessaire** puisque le brouillard unit la vision des personnages *connectés*.
- **Alternatives écartées** : Redis (latence ≈ 70–90 ms contre ≈ 140 ms au défaut de Solid Cable selon les mesures
  publiées ; l'écart se referme en baissant l'intervalle, sans composant de plus).
- **Conséquences** : latence bout en bout visée < 200 ms (POST + commit + diffusion). La rétention des messages
  (1 jour par défaut) n'est pas une source de vérité : l'état fait foi en base.

### ADR-05 — Visibilité : trois audiences et des projections serveur

- **Contexte** : règles impératives — rien de non autorisé ne quitte le serveur, même masqué ; brouillard unifié ;
  guide du MJ jamais transmis à un joueur ; e-mails jamais exposés.
- **Décision** : trois flux Action Cable, chacun alimenté par **une classe de projection unique**, seul endroit du code
  autorisé à sérialiser de l'état de jeu :

  | Flux | Abonnés | Projection | Contenu |
  |---|---|---|---|
  | `party:<id>:gm` | le MJ | `GmProjection` | carte complète, tous les pions, PNJ, combat, dés |
  | `party:<id>:table` | joueurs **et** TV | `TableProjection` | cases visibles et explorées, pions dans une case visible, dés, état de combat public |
  | `user:<id>` | un utilisateur | `PersonalProjection` | sa fiche, les PNJ rencontrés (liste commune à la table), invitations, notifications de génération, séances |

  Aucune projection n'appelle `to_json` sur un modèle : chaque champ est listé explicitement (liste blanche), ce qui
  rend l'absence de l'e-mail ou du guide du MJ vérifiable par un test de contrat.
- **Alternatives écartées** : un flux par joueur (inutile avec la règle d'union) ; filtrage côté client (interdit).
- **Conséquences** : la liste des PNJ rencontrés est collective (tranché, voir
  [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md)) : son contenu est le même pour tous les
  joueurs de la table, `PersonalProjection` ne fait que le relayer. Si un jour le brouillard devenait individuel, seul le flux `table` se
  scinde — le coût du retour en arrière est borné.

### ADR-06 — Domaine de règles en Ruby pur, aléa injectable

- **Contexte** : brouillard, dés, combat et règles de fiche sont les zones à tests obligatoires.
- **Décision** : un répertoire `app/domain/` de POROs sans dépendance à ActiveRecord :
  `Rules::Check` (d20 + mod, avantage/désavantage), `Rules::CharacterStats` (base 10 + race + métier + points,
  modificateur `floor((score − 10) / 2)`), `Fog::SymmetricShadowcasting` (algorithme d'Albert Ford : symétrique,
  donc « je te vois ⇔ tu me vois », ce qui sert aussi la portée *ciblée* en combat), `Combat::*`,
  `Equipment::AccessRule` (règle OU, « toutes/tous » = absence de contrainte), `MapGen::*`.
  Le hasard passe par un port `Rng` : `SecureRandom` en production, graine fixe en test.
- **Alternatives écartées** : logique dans les modèles (tests lents, couplage à la base) ; calcul du brouillard en
  SQL/PostGIS (surdimensionné : 40 × 30 = 1 200 cases, 11 sources de vision, < 5 ms en Ruby).
- **Conséquences** : état de carte stocké compact — terrain en `bytea` (1 octet/case), cases explorées en bitset
  `bytea`, verrou pessimiste par `map_state` pour sérialiser les coups concurrents. Génération de carte **à graine
  stockée** : « aperçu du tirage / retirer » = recalcul synchrone instantané avec une nouvelle graine.

### ADR-07 — Mutations en HTTP, WebSocket en réception seule

- **Contexte** : CSRF obligatoire sur toutes les mutations « y compris JSON/AJAX » ; TV strictement en lecture ;
  autorisation à la connexion **et** à chaque action.
- **Décision** : les canaux n'exposent **aucune** méthode d'action. L'île React poste en JSON avec l'en-tête
  `X-CSRF-Token` ; les écrans Hotwire postent en Turbo. Chaque contrôleur délègue à une **commande** unique
  (`Commands::MoveToken`…), réutilisée par les jobs.
- **Alternatives écartées** : actions `perform` sur les canaux (second chemin d'autorisation, CSRF non applicable au
  WebSocket — il faudrait compenser par le contrôle d'origine seul).
- **Conséquences** : toute règle de sécurité se teste en **request spec**, un seul format. L'abonnement aux canaux
  reste vérifié (`reject` si la politique refuse), et `allowed_request_origins` est fixé au domaine de production.

### ADR-08 — Interface : Hotwire, ViewComponent, CSS à tokens

- **Contexte** : 33 écrans maquettés, système visuel strict (« aucune variante inventée localement »), plusieurs
  écrans livrés en parallèle.
- **Décision** :
  - Turbo 8 (Drive, Frames, Streams, *morphing* pour les listes) et Stimulus pour l'interactivité locale.
  - **ViewComponent** pour chaque composant du design system (bouton, carte, input, segmented, badge de statut,
    ligne de liste, stepper de modificateur, badge de restriction, suppression bloquée…), catalogués dans
    **Lookbook** : c'est la référence consultée par toute revue d'interface.
  - **CSS natif** : tokens du §2 du design system en custom properties, `@layer reset, tokens, components, pages`,
    servi par Propshaft. Les mêmes variables sont lues par l'île React.
  - **Shell** : layout de partie avec la barre de partie et un `turbo-frame#shell_content` ; l'île carte se
    remonte à chaque affichage de l'onglet Carte et le client se reconnecte alors au canal (R7).
- **Alternatives écartées** : Tailwind (très efficace, mais rend triviale la création de variantes locales, exactement
  ce que la checklist de conformité interdit) ; tout-React (contraire au principe obligatoire « un seul composant en
  framework JS riche »).
- **Conséquences** : chaque lot d'interface livre ses composants avec une *preview* Lookbook — ajouté à la checklist
  d'acceptation.

### ADR-09 — Île React : carte et dés **[TRANCHÉ]**

- **Contexte** : canvas de carte (grille, pions, brouillard, halos), animation de dés en 3D dans une popup qui
  peut s'ouvrir **au-dessus de n'importe quel onglet**.
- **Décision** : React 19 en **JSX, sans TypeScript**, bundlé par Vite via le gem `vite_rails` (qui s'appuie sur
  `vite_ruby`). Le projet n'a qu'une seule technologie JavaScript : contrôleurs Stimulus et île React s'écrivent en
  JavaScript. Hotwire reste chargé par importmap ; l'île est un bundle Vite distinct, inclus uniquement par les pages
  qui en ont besoin. Deux points de montage dans ce même bundle et le même store **Zustand** : `MapIsland` (react-konva, couches séparées terrain / brouillard / pions /
  surcouches de combat, mise en cache des couches statiques) et `DiceOverlay` (dés 3D rendus avec **three.js** et **cannon-es** dans une popup,
  qui flotte au-dessus des pages Hotwire). Un seul *consumer* `@rails/actioncable`. Le résultat d'un dé est
  **tiré par le serveur avant l'animation** ; l'animation ne fait que converger vers une valeur connue, identique chez
  tous les clients ; sous `prefers-reduced-motion`, le résultat s'affiche sans animation.
- **Alternatives écartées** : PixiJS (WebGL, surdimensionné pour 1 200 cases) ; Konva sans React (moins de code
  déclaratif) .
- **Conséquences** : le contrat serveur/île est la zone la plus fragile d'un monolithe hybride ; il repose sur les
  projections à liste blanche côté serveur (**[OBLIGATOIRE]**, [`securite.md`](securite.md)). Aucun typage statique
  côté client ne le vérifie.

### ADR-10 — Authentification : Devise

- **Décision** : Devise (`database_authenticatable`, `registerable`, `recoverable`, `confirmable`, `lockable`,
  `rememberable`), `rate_limit` sur connexion, inscription et mot de passe oublié ; réponse identique que l'adresse
  existe ou non (déjà maquetté). Identifiant lisible `#XYZ-1234` : colonne dédiée, index unique, génération avec
  reprise sur collision, jamais recalculée ; normalisation des pseudos courts ou non alphabétiques (translittération,
  remplissage par `X`).
- **Retenu [TRANCHÉ]** : modules `database_authenticatable`, `registerable`, `recoverable`, `lockable`,
  `rememberable`, `validatable` ; **pas de `confirmable` en V1**. Verrouillage après 10 échecs, déverrouillage
  automatique après 1 heure ; `rate_limit` de 10 requêtes par 3 minutes et par adresse IP sur connexion,
  inscription et mot de passe oublié. Le reste de cet ADR reste une proposition.
- **Alternative écartée** : générateur d'authentification natif de Rails 8 (plus léger, mais pas d'inscription, de
  confirmation ni de verrouillage : il faudrait les écrire et les sécuriser soi-même). Le ticket Trello existant
  reste valable.

### ADR-11 — Autorisation : Pundit, vérification forcée

- **Contexte** : l'IDOR est le défaut historique du projet et la priorité n° 1 du board.
- **Décision** : Pundit. `ApplicationController` impose `after_action :verify_authorized` (actions membres) et
  `:verify_policy_scoped` (index) : **une action qui oublie d'autoriser lève une erreur en test**. Toute ressource de
  partie est chargée par `policy_scope(Party).find(params[:party_id])`, jamais par `Model.find(id)`. Les canaux
  réutilisent les mêmes politiques. Réponse **404** (et non 403) pour une ressource d'une autre table : on ne
  confirme pas son existence. Rôle MJ/joueur lu uniquement dans `party_memberships`.
- **Tests** : exemples partagés RSpec `it_behaves_like "une ressource cloisonnée à la partie"` appliqués à chaque
  route, avec la matrice (anonyme, étranger, joueur d'une autre table, joueur, MJ).
- **Alternatives écartées** : Action Policy (excellent, intégration native Action Cable, mais moins répandu) ;
  CanCanCan (règles centralisées difficiles à relire à ce volume) ; RLS PostgreSQL (défense en profondeur réelle,
  mais complexité disproportionnée pour la V1 — candidat V2).

### ADR-12 — Jetons hors session (TV, réponses de présence, invitations)

- **Décision** : table par type de jeton, stockant uniquement le **condensat SHA-256**, `expires_at`,
  `consumed_at`/`revoked_at` ; comparaison à temps constant ; valeur tirée de `SecureRandom`.
  - **Réponse de présence** : un jeton par envoi, usage unique (mise à jour conditionnelle
    `WHERE consumed_at IS NULL` pour l'idempotence), expiration à l'heure de la séance, aucune session ouverte.
  - **Lien du mode TV** **[TRANCHÉ]** : lien secret dans l'URL (`/tv/<date>-<nom>-<secret>`, secret d'au moins
    32 caractères tiré de `SecureRandom`), un seul lien actif par partie, durée de vie de 12 h prolongeable de 6 h par
    le MJ ; il ne donne accès qu'à `TvChannel` de sa partie, en réception seule ; révocation, expiration ou
    fermeture de la partie **déconnectent** les abonnements en cours (`ActionCable.server.remote_connections`). Plus
    de code d'appairage ni de page d'appairage ; la longueur du code (R4) est sans objet. Table `tv_links`
    (`party_id` en `ON DELETE RESTRICT`, `secret_digest`, `expires_at`, `revoked_at`, index unique partiel sur
    `party_id WHERE revoked_at IS NULL`). `TvChannel` porte les signaux de l'écran (`tv:party:<id>:screen`, par
    exemple la fin du mode dans 1 h) ; le contenu de la vue TV y ajoutera le flux « table » de la partie.

### ADR-13 — Jobs et planification : Solid Queue, garde à l'exécution

- **Contexte** : relances 48 h et rappels 24 h reprogrammés à chaque changement de date, annulés à la suppression ;
  aucun e-mail ne doit partir après coup.
- **Décision** : on **ne supprime pas** les jobs programmés, on les rend inoffensifs. Chaque `GameSession` porte un
  `schedule_version` incrémenté à chaque modification ; le job reçoit `(game_session_id, version)` et **ne fait rien**
  si la séance n'existe plus, si la version a changé ou si la date est passée. Tâches récurrentes (`recurring.yml`) :
  purge des jetons expirés, des présences mortes, dump hebdomadaire. Génération de partie découpée en étapes
  persistées (`generation_steps` : bible, carte, PNJ, armes, créatures) pour la progression lot par lot et la
  relance ciblée d'une étape en échec. Tableau de bord **Mission Control – Jobs**, derrière authentification.
- **Alternative écartée** : supprimer les `scheduled_executions` de Solid Queue (fonctionne, mais dépend des
  internes de la gem et laisse une fenêtre de course au moment de l'exécution).
- **Conséquences** : le critère « supprimer une séance annule les rappels » devient testable sans horloge réelle
  (`travel_to` + exécution du job).

### ADR-14 — E-mail : ActionMailer + Brevo **[DIFFÉRÉ]**

- **Statut** : **[DIFFÉRÉ]** — le choix du fournisseur d'envoi est repoussé à la fin de la bêta, avec le fournisseur IA
  et l'hébergement (voir [`points-ouverts.md`](points-ouverts.md)). Brevo est la proposition retenue à ce stade, pas
  une décision : aucun fournisseur n'est configuré d'ici là. Le reste de l'ADR (ActionMailer, `deliver_later`,
  limitation de débit, fuseau du destinataire) ne dépend pas de ce choix.
- **Décision** : envoi SMTP par **Brevo** (société française, offre gratuite permanente de 300 e-mails/jour sans carte
  bancaire, SPF/DKIM/DMARC), adresse d'expédition de service sans `Reply-To` humain. Le volume attendu (quelques
  envois par séance, quelques séances par mois et par table) reste très en dessous du plafond. Toujours
  `deliver_later` avec reprise automatique : un échec d'envoi n'annule jamais l'action. Limitation de débit par partie
  et par utilisateur via un compteur en base (`email_deliveries`), qui n'est pas un journal consultable (aucun journal d'envoi
  en V1, **[TRANCHÉ]**), et d'alerte si l'on approche du plafond journalier. Rendu dans le
  **fuseau du destinataire** (R5).
- **Alternatives écartées** : Scaleway TEM (choix précédent, cohérent avec un hébergement Scaleway abandonné) ;
  Postmark (excellente délivrabilité, payant, hors UE) ; SES (configuration plus lourde, compte AWS).

### ADR-15 — Génération IA : port interne + RubyLLM, sortie structurée

- **Contexte** : fournisseur différé au dernier lot ; bible scindée en livret joueurs / guide MJ ; révélation par
  chapitre par le MJ (tranchée, voir [`parties-et-generation.md`](parties-et-generation.md)).
- **Décision** : port `NarrativeGenerator#generate(pitch:, universe_summary:) → Bible` implémenté par un adaptateur
  **RubyLLM** (une API Ruby pour la plupart des fournisseurs : Anthropic, OpenAI, Gemini, Mistral…), le fournisseur
  et le modèle étant de la **configuration**. Demande en **sortie structurée JSON** : `{ livret: { chapitres: [...] },
  guide_mj: { sections: [...] } }`. Stockage en table `bible_chapters` (`audience: players|gm`, `position`,
  `revealed_at`). Un `FakeNarrativeGenerator` déterministe sert en dev et en test, ce qui permet de construire toute
  l'application **avant** de choisir le fournisseur.
- **Conséquences** : la révélation chapitre par chapitre ne coûte qu'une colonne et un filtre dans
  `TableProjection`. Le guide MJ ne peut pas fuiter : il n'est lu que
  par `GmProjection`.

### ADR-16 — Modèle de données : choix de modélisation

| Sujet | Choix |
|---|---|
| Séance | Entité **`GameSession`** (évite la collision avec la session HTTP) ; `SessionAttendance` → `GameSessionAttendance` |
| Modificateurs de race/métier | **Six colonnes entières** (`str_mod` … `cha_mod`, défaut 0, `NOT NULL`) plutôt qu'un JSONB : contrainte « six caractéristiques uniquement » garantie par le schéma |
| Restrictions d'objet | `all_races` / `all_jobs` booléens + tables `armory_allowed_races` / `armory_allowed_jobs` ; évaluation par `Equipment::AccessRule` |
| Valeurs dérivées de fiche | **Calculées**, jamais stockées (caractéristiques finales, modificateurs) ; seuls les 6 points répartis sont persistés, avec `CHECK (point ≥ 0)` et somme ≤ 6 validée serveur |
| Copie d'univers officiel / multivers | Service transactionnel `Universes::Copier`, colonne `source_universe_id` sur chaque élément copié ; fusion des doublons par **empreinte** (condensat des attributs mécaniques normalisés) — critère d'identité **[TRANCHÉ]** : mêmes modificateurs, mêmes compétences propres, mêmes restrictions (pour une arme : dégâts, portée, armure, restrictions), description ignorée |
| Pool de compétences | Table `skills` globale, seed de production, aucune route d'écriture |
| Carte | `map_states` : dimensions, graine, terrain `bytea`, explorées `bytea`, `published_at`, `lock_version` |
| Dates | `timestamptz` UTC partout ; `users.time_zone` (R5) |

### ADR-17 — Hébergement : un VPS OVHcloud + Kamal 2 (après benchmark d'hébergement, §6) **[DIFFÉRÉ]**

- **Statut** : **[DIFFÉRÉ]** — le choix de l'hébergement est repoussé à la fin de la bêta, avec les fournisseurs IA et
  e-mail (voir [`points-ouverts.md`](points-ouverts.md)). Ce qui suit est la proposition retenue à ce stade, et le
  benchmark du §6 la base de travail de ce choix ; aucun fournisseur n'est retenu et rien n'est déployé d'ici là.
  `assume_ssl`, qui dépend du proxy d'hébergement, reste désactivé (voir
  [`environnement-dev.md`](environnement-dev.md)).
- **Contexte** : cloud confirmé ; maintenabilité solo ; utilisateurs en France ; la version précédente (≈ 30–40 €/mois)
  a été jugée trop chère. Besoin réel : ≈ 1,5 Go de RAM en régime (Puma + Solid Queue ≈ 500 Mo, PostgreSQL réglé
  ≈ 300–500 Mo, proxy et système), une charge CPU très faible, une machine allumée en permanence.
- **Décision** : un **VPS-1 OVHcloud** (2 vCores, 4 Go, 40 Go NVMe, trafic illimité, IPv4 et sauvegarde quotidienne
  incluses, hébergé en France) à **3,81 € HT / 4,57 € TTC par mois avec engagement de 12 mois**, tout le reste en offres
  gratuites : Cloudflare R2 (fichiers et dumps), Brevo (e-mails), Sentry (erreurs), GitHub Actions et GHCR (CI et
  images). **Budget : ≈ 5–6 € TTC par mois**, nom de domaine compris (≈ 15 €/an pour un `.app`), hors IA.
  Déploiement **Kamal 2** depuis GitHub Actions, TLS automatique, déploiement sans coupure ; deux *destinations*
  Kamal, `production` et `staging`, sur la même machine.
- **Repli sans engagement** : **Hetzner CX23** (2 vCPU, 4 Go, 40 Go, Allemagne ou Finlande) à 5,49 € HT + IPv4 +
  sauvegardes (+20 %) ≈ **7 € HT / 8,50 € TTC par mois**, facturé à l'heure, pare-feu cloud gratuit. À préférer si
  vous voulez pouvoir tout arrêter à tout moment pendant la phase de développement.
- **Montée en charge** : VPS-2 OVHcloud (4 vCores, 8 Go, 7,21 € HT/mois engagé) ou CX33 Hetzner — un redéploiement
  Kamal sur la nouvelle machine et une restauration du dernier dump.
- **Alternatives écartées** : voir le benchmark complet au §6 (Scaleway, AWS Lightsail, Fly.io, Render, Scalingo,
  Oracle Always Free).
- **Conséquences** : la VM est à maintenir (mises à jour de sécurité automatiques `unattended-upgrades`, SSH par clé
  uniquement, pare-feu réseau limité à 22/80/443). **À vérifier dans le configurateur OVHcloud avant commande** : le
  prix sans engagement et la localisation exacte du datacenter (le prix affiché « à partir de » correspond à un
  engagement de 12 mois).

### ADR-18 — Environnement de développement

- **Décision** :
  - `bin/setup` idempotent (dépendances, base, **seeds de dev** : un univers de test complet, deux tables, sept
    fiches reprenant les données de maquette), puis `bin/dev` (Foreman) : `web` (Puma + jobs en plugin) et `vite`.
  - Dérivation par worktree : `WORKTREE_SLUG` = nom du worktree ; base `wm84_dev_<slug>` / `wm84_test_<slug>`
    (**[TRANCHÉ]** : format `wm84_<env>_<worktree>`) ;
    **`PORT` et `VITE_RUBY_PORT` dérivés d'un hachage du slug** (R6), affichés au démarrage.
  - PostgreSQL local unique (installé sur le poste), pas de Docker en dev.
  - `.env.example` + `config/credentials/*.yml.enc` par environnement ; `bin/doctor` qui vérifie versions, base,
    ports libres et variables manquantes — une session qui démarre à froid lance une commande et lit un diagnostic.

### ADR-19 — Tests, CI et fusion **[TRANCHÉ]**

- **Décision** :
  - RSpec : unitaires sur `app/domain` (brouillard, combat, dés, règles de fiche — **100 % des branches**), request
    specs (sécurité, matrice IDOR), specs de canaux (`have_broadcasted_to`), specs de projections (listes blanches),
    specs de jobs avec `travel_to`, system specs Capybara + **Playwright** sur les parcours critiques (création de
    partie, création de fiche, déplacement vu par deux joueurs + TV).
  - Vitest + Testing Library pour l'île React (fichiers `*.test.jsx` ou `*.test.js`) ; ESLint.
  - CI GitHub Actions : RuboCop (`rubocop-rails-omakase`), Brakeman, bundler-audit, npm audit, tests Ruby et JS.
  - **Fusion** : après la revue de code et la revue de sécurité ([`git-branches.md`](git-branches.md)), jamais par
    un auto-merge. *Ruleset* GitHub sur `main` : **CI verte obligatoire**, sans approbation obligatoire (compte
    unique, et GitHub interdit d'approuver sa propre PR ; la relecture est déposée en commentaire). Chemins du cœur du modèle, listés dans `CODEOWNERS` : `db/migrate/**`, `db/schema.rb`,
    `app/models/{user,party,party_membership}.rb`, `app/policies/**`, `app/domain/projections/**`,
    `config/deploy*.yml` — leurs PR sont fusionnées comme les autres, sous le verrou ci-dessous.
  - Verrou « une seule branche à la fois sur le cœur du modèle » : label GitHub `core-model` posé automatiquement par la CI sur
    toute PR touchant ces chemins ; on vérifie l'absence de PR ouverte portant ce label avant de démarrer.

### ADR-20 — Sécurité transverse

- `force_ssl` + HSTS ; cookies `Secure`, `HttpOnly`, `SameSite=Lax` ; **CSP stricte à nonce** (assouplie
  uniquement en dev pour le serveur Vite) ; `allowed_request_origins` Action Cable ; `rate_limit` sur toutes les
  entrées publiques (connexion, inscription, `/tv`, liens d'e-mail, rejoindre par code).
- Secrets : Rails credentials par environnement ; secrets Kamal lus depuis les *secrets* GitHub Actions ; aucun
  secret dans l'image.
- Brakeman et bundler-audit bloquants en CI ; Dependabot hebdomadaire : pour les gems, versions mineures et
  correctifs regroupés en une seule PR, versions majeures en une PR chacune ; pour les GitHub Actions, toutes les
  mises à jour en une seule PR.
- Les e-mails d'utilisateurs n'apparaissent dans **aucune** projection ni aucun JSON (test de contrat dédié).

### ADR-21 — Observabilité et exploitation

- **Sentry** (hébergement UE, offre gratuite suffisante au démarrage) : erreurs Ruby et JS, traces de performance
  échantillonnées. Journaux via `kamal app logs`. Sonde externe sur `/up`.
- Runbook `docs/exploitation.md` : déployer, revenir en arrière (`kamal rollback`), restaurer une sauvegarde, faire
  tourner un secret, relancer une génération en échec — rédigé dès la phase 0, testé une fois par vous.

---

## 4. Effets sur les points ouverts

### Points techniques que ce document tranche

| Point (`points-ouverts.md`) | Décision |
|---|---|
| Persistance de la connexion Action Cable entre onglets | Reconnexion au canal à chaque changement d'onglet, indicateur « Reconnexion… » au-delà d'une seconde (ADR-08, R7) |
| Critère « petit changement » vs cœur du modèle | Chemins `CODEOWNERS` + label `core-model` (ADR-19) |

### Points techniques [DIFFÉRÉ]

| Point (`points-ouverts.md`) | Proposition à ce stade |
|---|---|
| Fournisseur cloud précis | **[DIFFÉRÉ]** à la fin de la bêta. Proposition : VPS OVHcloud (France), PostgreSQL sur la VM, Kamal 2 (ADR-17) ; repli Hetzner CX23 |
| Fournisseur d'envoi d'e-mails | **[DIFFÉRÉ]** à la fin de la bêta. Proposition : Brevo, offre gratuite (ADR-14) |

### Points fonctionnels qui restent ouverts (aucun n'est bloquant pour démarrer l'infra)

Fournisseur IA (dernier lot), séances récurrentes (**[DIFFÉRÉ]** après la V1 : change le modèle). Le journal d'envoi
n'est pas retenu en V1 ; le critère d'identité mécanique des doublons est tranché (mêmes modificateurs, mêmes
compétences propres, mêmes restrictions (pour une arme : dégâts, portée, armure, restrictions), description ignorée).

### Nouveaux points soulevés par ce document

1. ~~Longueur du code d'appairage TV~~ — sans objet : le mode TV s'ouvre par un lien secret (ADR-12).
2. **Fuseau horaire stocké sur le compte** — nécessaire aux e-mails (R5) ; ajoute un champ au Profil.
3. **Mise en production dès la phase 0** au lieu de la fin de V1 (R1) — modifie `environnement-dev.md`.
4. **Compatibilité Ruby 4.0** des gems — à vérifier au premier ticket d'infra (ADR-01).

---

## 5. Documents du projet à mettre à jour si ces décisions sont validées

| Document | Modification |
|---|---|
| `architecture.md` | Tableau de stack (versions, Solid Cable/Cache, Pundit, ViewComponent, RubyLLM, OVHcloud) ; principe « mutations HTTP, WebSocket descendant » ; `GameSession` |
| `flux-temps-reel.md` | Flux 1–3 : émission par POST, diffusion sur trois flux, numéro de séquence et resynchronisation |
| `environnement-dev.md` | Ports dérivés, `bin/doctor`, Docker de production avancé en phase 0 |
| `git-branches.md` | Verrou de concurrence : `CODEOWNERS` et label `core-model` |
| `exigences-non-fonctionnelles.md` | Hébergeur retenu, cible de latence < 200 ms, critère de séparation du rôle `jobs` |
| `securite.md` | Lien secret du mode TV, stockage des jetons en condensat, réponse 404 sur ressource étrangère |
| Board Trello (épic Infra dev) | Ajouter : « Déploiement Kamal staging/production », « bin/doctor + ports par worktree », « Vérification compatibilité Ruby 4.0 » |

---

## 6. Benchmark d'hébergement

> **[DIFFÉRÉ]** Le choix de l'hébergement est repoussé à la fin de la bêta (voir ADR-17). Ce comparatif et sa
> recommandation restent la base de travail de ce choix ; ils ne retiennent aucun fournisseur.

**Besoin comparé** : une application Rails + PostgreSQL allumée 24 h/24, ≈ 2 à 4 Go de RAM, WebSocket longue durée,
un worker permanent, données en Europe. Prix relevés le 24/09/2026 ; « HT » et « TTC » précisés quand la source le fait,
les prix en dollars sont hors taxes.

| # | Solution | Ce qu'on obtient | Coût mensuel | Verdict |
|---|---|---|---|---|
| 1 | **OVHcloud VPS-1** + PG sur la VM | 2 vCores, 4 Go, 40 Go NVMe, France, sauvegarde quotidienne et IPv4 incluses | **3,81 € HT / 4,57 € TTC** (engagement 12 mois) | **Retenu** : le moins cher des offres sérieuses, en France, sauvegarde incluse |
| 2 | **Hetzner CX23** + PG sur la VM | 2 vCPU, 4 Go, 40 Go, Allemagne/Finlande, pare-feu cloud gratuit | 5,49 € HT + IPv4 + sauvegardes ≈ **7 € HT / 8,50 € TTC**, à l'heure | **Repli sans engagement** |
| 3 | OVHcloud VPS-2 / Hetzner CX33 | 4 vCPU, 8 Go | ≈ 7,21 € HT (OVH engagé) / 8,49 € HT (Hetzner) | Palier de montée en charge |
| 4 | Scaleway DEV1-S + PG sur la VM | 2 vCPU, **2 Go** | ≈ 6,55 € | Écarté — 2 Go trop justes avec PostgreSQL et le staging |
| 5 | Scaleway DEV1-M + PG managé (version précédente) | 3 vCPU, 4 Go + base managée avec PITR | ≈ 26 € + stockage et e-mail ≈ **30–40 €** | Écarté — Confort d'exploitation réel, mais 6 à 8 fois plus cher |
| 6 | AWS Lightsail | 4 Go : 24 $ ; base managée dès 15 $ ; instantanés 0,05 $/Go | ≈ **39 $ et plus** | Écarté — 4 à 5 fois le prix d'un VPS européen à RAM égale |
| 7 | AWS offre gratuite | 100 $ de crédits (+100 $ selon usage) | 0 € pendant **6 mois maximum** | Écarté — Temporaire : ne finance pas un projet qui doit durer |
| 8 | Fly.io | machine 1 Go allumée en permanence ≈ 14 $ (calcul, volume, instantanés, IPv4) | ≈ **14 $ + base** | Écarté — Facturation en six compteurs, 1 Go insuffisant |
| 9 | Render | web Standard 25 $ (Starter 7 $ trop petit), PostgreSQL dès 7 $ (1 Go) | ≈ **32 $ et plus** | Écarté — Simple mais cher ; l'offre gratuite se met en veille après 15 min |
| 10 | Scalingo (PaaS français) | conteneur 1 Go 28,80 € + PostgreSQL Business 20 € | ≈ **50–60 €** | Écarté — Zéro serveur à gérer, mais le plus cher |
| 11 | Oracle Cloud Always Free | ARM 2 OCPU, 12 Go (limites **divisées par deux en juin 2026**, sans annonce) | 0 € | Écarté — Gratuit mais imprévisible : limites modifiées sans préavis, ressources non recréables au-delà |
| 12 | PostgreSQL serverless gratuit (Neon, Supabase) | base qui se met en veille | 0 € | Écarté — Incompatible : Solid Queue et Solid Cable interrogent la base en continu |

**Services annexes retenus, tous gratuits à ce volume** : Cloudflare R2 (10 Go, sortie gratuite), Brevo
(300 e-mails/jour), Sentry (offre gratuite), GitHub Actions et GHCR.

**Ce qu'on perd par rapport à la version à 30–40 €** — à accepter en connaissance de cause :

- la **restauration à la minute près** (PITR) : la perte maximale passe à 24 h de données (dump quotidien) ; on peut
  descendre à 6 h en lançant le dump quatre fois par jour, sans surcoût ;
- l'**administration de la base** : mises à jour, espace disque et test de restauration sont à votre charge (runbook) ;
- la **haute disponibilité** : une seule machine ; si elle tombe, l'application est indisponible le temps de la
  redéployer ailleurs (≈ 30 min avec Kamal et le dernier dump). Pour quelques tables entre amis, c'est acceptable.

---

## Sources

- [Rails 8.1.4 has been released (24/09/2026)](https://rubyonrails.org/2026/9/24/Rails-Version-8-1-4-has-been-released)
- [Rails 8.0.5 and 8.1.3 released](https://rubyonrails.org/2026/3/24/Rails-Versions-8-0-5-and-8-1-3-have-been-released)
- [Ruby on Rails — endoflife.date](https://endoflife.date/rails)
- [Ruby 4.0.7 Released (15/09/2026)](https://www.ruby-lang.org/en/news/2026/09/15/ruby-4-0-7-released/)
- [Ruby 4.0 changes — rubyreferences](https://rubyreferences.github.io/rubychanges/4.0.html)
- [Rails 8.0: No PaaS Required](https://rubyonrails.org/2024/11/7/rails-8-no-paas-required)
- [An Honest Take on Deploying Rails with Kamal](https://www.ivanturkovic.com/2026/02/06/honest-take-kamal-rails-deployment/)
- [Deploy Rails 8 with Kamal 2: A Production-Ready Setup](https://ttb.software/2026/02/22/deploy-rails-8-kamal-2-production-guide/)
- [Single-Server Deployment for Rails 8 + Postgres with Kamal](https://gingerdev.substack.com/p/singleserver-deployment-for-rails)
- [rails/solid_cable — README (polling, rétention, mesures de latence)](https://github.com/rails/solid_cable)
- [Rails 8 in Production: Is the Solid Stack Enough to Replace Redis + Sidekiq?](https://rubylearning.com/blog/2026/03/16/rails-8-solid-stack-vs-redis-sidekiq-production/)
- [Rails 8 SolidCable: Database-Backed WebSockets Guide — Saeloun](https://blog.saeloun.com/2026/05/26/rails-8-solid-cable-database-backed-websockets/)
- [RubyLLM](https://rubyllm.com/) et [RubyLLM 2.0: Providers, Protocols, and Provider Gems](https://paolino.me/rubyllm-2-0-providers-and-protocols/)
- [Scaleway — Virtual Instances Pricing](https://www.scaleway.com/en/pricing/virtual-instances/)
- [Scaleway — Managed Databases pricing](https://www.scaleway.com/en/pricing/managed-databases/) et [Scaleway Managed PostgreSQL Pricing 2026 — HostStack](https://hoststack.dev/blog/scaleway-postgresql-pricing-2026)
- [Scaleway — Transactional Email capabilities and limits](https://www.scaleway.com/en/docs/transactional-email/reference-content/tem-capabilities-and-limits/)
- [Scaleway — Serverless Containers FAQ](https://www.scaleway.com/en/docs/serverless-containers/faq/)
- [Scalingo Pricing](https://scalingo.com/pricing)
- [OVHcloud — VPS](https://www.ovhcloud.com/fr/vps/)
- [Next — OVHcloud augmente le prix de ses VPS 2026](https://next.ink/225720/ovhcloud-augmente-fortement-le-prix-de-ses-vps-2026-et-ipv4/)
- [Hetzner — Price adjustment 15 June 2026](https://docs.hetzner.com/general/infrastructure-and-availability/price-adjustment/)
- [Hetzner Cloud pricing after the 2026 increase — Bitdoze](https://www.bitdoze.com/hetzner-cloud-cost-optimized-plans/)
- [Amazon Lightsail pricing 2026 — CloudBurn](https://cloudburn.io/blog/amazon-lightsail-pricing)
- [AWS Free Tier : 200 $ de crédits, plan de 6 mois](https://aws.amazon.com/about-aws/whats-new/2025/07/aws-free-tier-credits-month-free-plan/)
- [Fly.io metered bill vs a flat Hetzner box — bex.co](https://bex.co/blog/2026/09/05/flyio-metered-bill-predictability-trial)
- [Render pricing breakdown 2026 — Deploy Handbook](https://deployhandbook.com/pricing/render)
- [Oracle halves Free Tier Ampere A1 limits — InfoQ](https://www.infoq.com/news/2026/07/oracle-cloud-free-tier-limits/)
- [Brevo — Free SMTP server](https://www.brevo.com/free-smtp-server/)
- [Cloudflare R2 free tier — Nubbo](https://nubbo.app/blog/cloudflare-r2-free-tier/)
- [Hetzner — Price adjustment 15 June 2026 (CX43, CPX, CAX)](https://docs.hetzner.com/general/infrastructure-and-availability/price-adjustment/)
- [Symmetric Shadowcasting — Albert Ford](https://www.albertford.com/shadowcasting/)
- [Red Blob Games — 2D Visibility](https://www.redblobgames.com/articles/visibility/)
