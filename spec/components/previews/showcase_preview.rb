# Lookbook group "showcase": the screens the public site shows, built with the
# real components and the data of one fictional evening (ShowcaseSamples). Each
# preview renders in the colour scheme of the browser, at a fixed width, and
# marks what is photographed with data-capture (script/capture_showcase.mjs
# writes site/images/<capture>-clair|sombre.webp from it). The cable and the
# server are doubles; nothing is saved.
class ShowcasePreview < ViewComponent::Preview
  # @label Résultats de lancers et ordre d'initiative (héros)
  def hero_results = render_with_template(template: "showcase/hero_results")

  # @label Tablette de Maëlle (héros)
  def hero_tablets = render_with_template(template: "showcase/hero_tablets")

  # @label Lancer physique d'Oren (soirée)
  def evening_tablet = render_with_template(template: "showcase/evening_tablet")

  # @label Suivi de génération
  def party_generation = render_with_template(template: "showcase/party_generation")

  # @label Pitch publié, étape 3 sur 3
  def party_pitch = render_with_template(template: "showcase/party_pitch")

  # @label Choix de l'univers
  def universe_choice = render_with_template(template: "showcase/universe_choice")

  # @label Doublons d'un multivers
  def multiverse_duplicates = render_with_template(template: "showcase/multiverse_duplicates")

  # @label Créatures du MJ
  def creatures = render_with_template(template: "showcase/creatures")

  # @label PNJ rencontrés
  def npcs_met = render_with_template(template: "showcase/npcs_met")

  # @label Création de fiche, étape 3
  def sheet_creation = render_with_template(template: "showcase/sheet_creation")

  # @label Fiche d'Oren terminée
  def sheet_done = render_with_template(template: "showcase/sheet_done")

  # @label Arsenal du MJ
  def arsenal = render_with_template(template: "showcase/arsenal")

  # @label Sac de Selka
  def bag = render_with_template(template: "showcase/bag")

  # @label Planning
  def planning = render_with_template(template: "showcase/planning")

  # @label Détail d'une séance côté MJ
  def session_detail = render_with_template(template: "showcase/session_detail")

  # @label Écran TV complet
  def tv_screen = render_with_template(template: "showcase/tv_screen")

  # @label Éditeur de carte
  def map_editor = render_with_template(template: "showcase/map_editor")

  # @label Présence des joueurs
  def presence = render_with_template(template: "showcase/presence")

  # @label Carte du MJ, sans brouillard
  def fog_gm = render_with_template(template: "showcase/fog", locals: { name: "carte-mj", fog: false })

  # @label Carte d'un joueur, avec brouillard
  def fog_player = render_with_template(template: "showcase/fog", locals: { name: "carte-joueur", fog: true })

  # @label Plateau de dés, quatre finitions
  def dice_tray = render_with_template(template: "showcase/dice_tray")

  # @label Tour de combat du MJ
  def combat_turn = render_with_template(template: "showcase/combat_turn")
end
