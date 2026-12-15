# Stratégie de tests

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Avec plusieurs tâches menées en parallèle (voir [`environnement-dev.md`](environnement-dev.md)), les tests automatisés ne sont pas une option de confort : c'est le seul moyen fiable de vérifier, d'une session à l'autre, que rien n'a été cassé.

## Framework

**[TRANCHÉ]** RSpec (standard de l'écosystème Rails), avec une couverture en tests unitaires et tests d'intégration.

## Périmètre obligatoire

**[OBLIGATOIRE]** Toute logique métier critique doit être couverte par des tests automatisés avant qu'un lot la concernant soit considéré comme terminé. Sont explicitement critiques :

- **Scoping et sécurité** (voir [`securite.md`](securite.md)) : toute route ou requête exposant une ressource (`Party`, `Character`, référentiel d'univers...) doit être testée pour vérifier qu'un utilisateur non autorisé ne peut ni la lire ni la modifier — le pendant testé de chaque règle **[OBLIGATOIRE]** de sécurité.
- **Calcul du brouillard de guerre** (voir [`carte-et-brouillard-de-guerre.md`](carte-et-brouillard-de-guerre.md)) : shadowcasting, gestion des 3 états, historique partagé, union de la vision de tous les joueurs, non-révélation lors d'une attaque de zone.
- **Résolution du combat** (voir [`combat.md`](combat.md)) : initiative, économie d'actions, déclenchement du mode combat, type de portée (ciblée/zone).

Cette exigence s'étend, par cohérence, à toute autre règle déjà marquée **[OBLIGATOIRE]** ailleurs dans la documentation (ex. moteur de résolution d20/avantage-désavantage, blocage de suppression référentielle en cas d'utilisation) — le principe general est : une règle métier explicitement impérative dans ce cahier des charges doit être vérifiable par un test, pas seulement respectée dans le code.

## Matrice de cloisonnement : exemples partagés

**[OBLIGATOIRE]** Toute route exposant une ressource de partie applique les exemples partagés `une ressource cloisonnée à la partie` (`spec/support/isolation_matrix_examples.rb`). Ils jouent une requête par profil :

| Profil | Attendu |
|---|---|
| anonyme | redirection vers la connexion (HTML) ou 401 (JSON) |
| étranger (sans appartenance) | 404 |
| joueur d'une autre partie | 404 |
| joueur | succès, ou 404 si `allowed_roles` vaut `:gm_only` |
| MJ | succès |
| ressource d'une autre partie, demandée sous l'URL d'une partie accessible | 404 |

Pour un refus sur une mutation, les exemples vérifient le statut et que `unchanged_data` n'a pas changé. Les parties, comptes (`party`, `other_party`, `game_master`, `player`, `stranger`, `other_table_player`), la connexion par le vrai formulaire et le jeton CSRF sont fournis. Paramètres, à surcharger par `let` :

- `request_verb` : `:get`, `:post`, `:patch` ou `:delete` ;
- `request_format` : `:html` (défaut) ou `:json` ;
- `path_for_party` : `->(party) { chemin de la ressource de cette partie }` ;
- `allowed_roles` : `:members` (défaut) ou `:gm_only` ;
- `unchanged_data` : `-> { valeur }`, relue avant et après un refus ; obligatoire hors `:get` ;
- `other_party_resource_path` (optionnel) : `->(party, other_party) { chemin, sous l'URL de party, d'une ressource de other_party }`.

```ruby
RSpec.describe "Suppression d'un PNJ", type: :request do
  it_behaves_like "une ressource cloisonnée à la partie" do
    let(:request_verb) { :delete }
    let(:allowed_roles) { :gm_only }
    let(:path_for_party) { ->(party) { "/parties/#{party.id}/npcs/#{party.npcs.first.id}" } }
    let(:unchanged_data) { -> { Npc.count } }
    let(:other_party_resource_path) { ->(party, other) { "/parties/#{party.id}/npcs/#{other.npcs.first.id}" } }
  end
end
```

Les données de la ressource (PNJ, carte…) se préparent dans un `before` du contexte appelant. L'outil est lui-même éprouvé sur des routes volontairement vulnérables, déclarées dans la suite uniquement (`spec/requests/shared_isolation_examples_spec.rb`).

## Ce qui reste à la main du prestataire

Le détail de l'organisation des specs (structure de dossiers, factories, mocks du fournisseur IA pour les tests de génération de partie, tests de canaux Action Cable) est laissé à la discrétion du prestataire, tant que le périmètre ci-dessus est couvert.
