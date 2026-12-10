require "rails_helper"
require "json"

# Acceptance (Trello TsIH1iDQ "Écran MJ : carte « générer ou grille vide »
# (réglages, aperçu du tirage, autre tirage, utiliser et retoucher, carte
# vierge)"), server side: what the page of the Carte tab hands to the map
# island, and the answers the screen relies on. The island itself is covered
# by app/frontend/components/MapGeneration.test.jsx (Vitest).
#
# Contract asked of the developer, on top of the one of the map island page
# (spec/requests/map_tab/map_tab_spec.rb, Trello PWjNILfU) and of the publish
# button (spec/requests/map_tab/map_publish_button_spec.rb, Trello YcQr9wZu).
# The ticket leaves the names free, the specs need fixed ones:
# - the labels of the screen live in config/locales/fr.yml and reach the
#   game master's island under `labels.generation` (keys listed in
#   PLANK_LABELS and in MapGeneration.test.jsx); `labels.generation.ambiances`
#   is keyed by exactly the MapGen::Generator::AMBIANCES keys;
# - a player's props carry no `generation` key: a player is never handed the
#   generation screen;
# - the island sends its requests as JSON (Content-Type application/json) to
#   the existing routes POST /parties/:party_id/map_preview and
#   POST /parties/:party_id/map (Trello ani4jf9Y); a 422 carries
#   `field_errors` (Trello ZVuHzXsR) next to `errors`.

# Texts the screen spec compares to (kept out of the example group's block).
module MapGenerationScreenTexts
  # Texts of the plank CarteGeneration.dc.html, passed as they are (straight
  # or typographic apostrophe both accepted).
  PLANK_LABELS = {
    "heading" => "Cette partie n’a pas encore de carte",
    "intro" => "Générez-en une à partir de quelques réglages, ou partez d’une grille vide. Dans les deux cas " \
               "vous la retouchez dans l’éditeur avant de la publier aux joueurs.",
    "generate_title" => "Générer une carte",
    "size" => "Dimensions de la grille",
    "ambiance" => "Ambiance",
    "cities" => "Nombre de villes",
    "cities_hint" => "deux au maximum",
    "density" => "Densité d’obstacles",
    "notice" => "La génération ne touche ni aux PNJ ni à la bible déjà produits.",
    "preview" => "Aperçu du tirage",
    "reroll" => "Autre tirage",
    "use" => "Utiliser et retoucher",
    "blank_title" => "Carte vierge",
    "blank_intro" => "Une grille vide aux dimensions choisies. Vous dessinez terrain, murs, villes et point de " \
                     "départ vous-même dans l’éditeur.",
    "open_editor" => "Ouvrir l’éditeur"
  }.freeze
  PLANK_AMBIANCES = { "forest" => "Forêt", "underground" => "Souterrain", "coast" => "Côte", "city" => "Cité",
                      "ruins" => "Ruines" }.freeze
  # Labels without a plank text (decision of the client of 22/11/2026: custom size).
  FREE_LABELS = %w[custom_size width height].freeze
  # Words of the game master's controls, never shown to anyone else.
  GM_CONTROLS = /Autre tirage|Utiliser et retoucher|Ouvrir l[’']éditeur|Carte vierge|Générer une carte/
end

RSpec.describe "Carte tab: « générer ou grille vide » screen of the game master", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:json_headers) { { "ACCEPT" => "application/json", "CONTENT_TYPE" => "application/json" } }
  let(:settings) { { ambiance: "underground", cities: 2, density: 55 } }

  let(:party) { create(:party, :ready, name: "Sous les Racines d’Ombrelieu") }
  let(:other_party) { create(:party, :ready, name: "Table voisine") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:stranger) { create_account(3) }
  let!(:other_table_player) { create_account(4).tap { |account| join(other_party, account, player_role) } }

  def map_tab_path(for_party = party, role = :gm)
    path = TabRegistry.find(:map, role)&.path_for(for_party)
    raise "the entry `map` of TabRegistry has no page for #{role} (feature absent: map island not merged)" if path.nil?

    path
  end

  # A fresh session per account: Devise keeps a signed-in session otherwise.
  def visit_as(account, for_party = party)
    reset!
    sign_in_via_form(email: account.email) if account
    get map_tab_path(for_party)
  end

  def document = Nokogiri::HTML(response.body)

  def island_props
    element = document.at_css('[data-island="map"]')
    raise "no [data-island=\"map\"] element in the page" if element.nil?

    JSON.parse(element["data-island-props"].to_s)
  end

  def generation_labels = island_props.dig("labels", "generation")

  # Text a user sees: the page without the serialized props of the islands.
  def visible_text
    page = document
    page.css("[data-island-props]").each { |node| node.remove_attribute("data-island-props") }
    page.css("script, style").each(&:remove)
    page.at_css("body")&.text.to_s
  end

  def normalize(text) = text.to_s.tr("’", "'").squish

  def post_json(path, params)
    post path, params: params.to_json, headers: json_headers
  end

  def preview_as_gm(params)
    sign_in_via_form(email: game_master.email)
    post_json("/parties/#{party.id}/map_preview", params)
  end

  def save_as_gm(params)
    sign_in_via_form(email: game_master.email)
    post_json("/parties/#{party.id}/map", params)
  end

  def field_errors = response.parsed_body["field_errors"]

  describe "criterion 1: Étant donné un joueur, un étranger ou un anonyme / Quand il ouvre l'onglet Carte d'une " \
           "table sans carte / Alors il ne voit ni les réglages de génération ni les actions MJ (page « introuvable » " \
           "ou état sans contrôle MJ)" do
    it "hands a player of the table no generation labels (no `generation` key in his props)" do
      visit_as(player)

      expect(response).to have_http_status(:ok)
      expect(island_props["role"]).to eq("player")
      expect(island_props.fetch("labels", {})).not_to have_key("generation")
    end

    it "shows a player of the table none of the game master's controls, nor in the HTML received" do
      visit_as(player)

      expect(visible_text).not_to match(MapGenerationScreenTexts::GM_CONTROLS)
      expect(response.body).not_to match(MapGenerationScreenTexts::GM_CONTROLS)
    end

    it "answers 404 to a player of another table who forges the party id, with no generation label" do
      visit_as(other_table_player)

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to match(MapGenerationScreenTexts::GM_CONTROLS)
    end

    it "answers 404 to a signed-in stranger, with no generation label" do
      visit_as(stranger)

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to match(MapGenerationScreenTexts::GM_CONTROLS)
    end

    it "sends an anonymous visitor to sign in, with no generation label" do
      visit_as(nil)

      expect(response.status).to eq(302).or eq(401)
      expect(response.body).not_to match(MapGenerationScreenTexts::GM_CONTROLS)
    end

    it "refuses the preview and the save to a player of the table (404), nothing written" do
      sign_in_via_form(email: player.email)
      post_json("/parties/#{party.id}/map_preview", settings.merge(width: 30, height: 20))
      expect(response).to have_http_status(:not_found)

      post_json("/parties/#{party.id}/map", mode: "empty", width: 30, height: 20)
      expect(response).to have_http_status(:not_found)
      expect(MapState.where(party: party)).not_to exist
    end
  end

  describe "criterion 5: Étant donné l'écran livré / Quand on le compare à la planche carte « générer ou grille " \
           "vide », au design system et aux règles d'accessibilité / Alors blocs, hiérarchie et libellés " \
           "(config/locales/fr.yml) sont conformes" do
    it "hands the game master's island every text of the plank, as it is" do
      visit_as(game_master)

      expect(generation_labels).to be_a(Hash), "no labels.generation in the game master's props"
      MapGenerationScreenTexts::PLANK_LABELS.each do |key, text|
        expect(normalize(generation_labels[key])).to eq(normalize(text)), "labels.generation.#{key}"
      end
    end

    it "hands the labels of the custom size (custom_size, width, height), non-empty" do
      visit_as(game_master)

      MapGenerationScreenTexts::FREE_LABELS.each do |key|
        expect(generation_labels.to_h[key].to_s.strip).not_to be_empty, "labels.generation.#{key}"
      end
    end

    it "writes the seed of the draw as « Tirage %{seed} »" do
      visit_as(game_master)

      expect(generation_labels.to_h["seed"]).to eq("Tirage %{seed}")
    end

    it "names exactly the ambiances of the generator, with the names of the plank" do
      visit_as(game_master)

      ambiances = generation_labels.to_h["ambiances"]
      expect(ambiances.to_h.keys).to match_array(MapGen::Generator::AMBIANCES)
      expect(ambiances).to eq(MapGenerationScreenTexts::PLANK_AMBIANCES.slice(*MapGen::Generator::AMBIANCES))
    end

    it "keeps the texts of the screen in config/locales/fr.yml, none hard-coded in the island's code" do
      sources = Dir[Rails.root.join("app/frontend/**/*.{js,jsx}")].reject { |path| path.match?(/\.test\.jsx?\z/) }
      texts = MapGenerationScreenTexts::PLANK_LABELS.values_at("heading", "reroll", "use", "blank_title", "notice").map { |text| normalize(text) }

      offenders = sources.select { |path| texts.any? { |text| normalize(File.read(path)).include?(text) } }
      expect(offenders).to be_empty
    end
  end

  describe "criterion 6: Étant donné le MJ qui choisit la taille « personnalisée » et saisit une largeur ou une " \
           "hauteur supérieure à 100 ou inférieure à 1 / Quand il demande un aperçu ou un enregistrement / Alors le " \
           "serveur refuse, le message de `field_errors` (`width` ou `height`) est écrit, et aucune carte n'est " \
           "écrite ; 1 et 100 sont acceptés et chacune des trois tailles prédéfinies produit un aperçu de ces " \
           "dimensions" do
    it "refuses a JSON preview 101 cells wide with a French `field_errors.width`, nothing written" do
      preview_as_gm(settings.merge(width: 101, height: 30))

      expect(response).to have_http_status(:unprocessable_content)
      expect(field_errors.to_h["width"]).to be_an(Array).and(be_present)
      expect(MapState.where(party: party)).not_to exist
    end

    it "refuses a JSON preview 0 cells high with a French `field_errors.height`" do
      preview_as_gm(settings.merge(width: 30, height: 0))

      expect(response).to have_http_status(:unprocessable_content)
      expect(field_errors.to_h["height"]).to be_an(Array).and(be_present)
    end

    it "refuses a JSON blank-grid save 101 cells wide with `field_errors.width`, no map written" do
      save_as_gm(mode: "empty", width: 101, height: 30)

      expect(response).to have_http_status(:unprocessable_content)
      expect(field_errors.to_h["width"]).to be_an(Array).and(be_present)
      expect(MapState.where(party: party)).not_to exist
    end

    it "refuses a JSON generated save 0 cells high with `field_errors.height`, no map written" do
      save_as_gm(settings.merge(mode: "generated", seed: 7, width: 30, height: 0))

      expect(response).to have_http_status(:unprocessable_content)
      expect(field_errors.to_h["height"]).to be_an(Array).and(be_present)
      expect(MapState.where(party: party)).not_to exist
    end

    # A 1 × 1 grid holds a single city (Trello 55viUnDv): it is asked with one.
    [ [ 30, 20, 2 ], [ 40, 30, 2 ], [ 60, 40, 2 ], [ 1, 100, 2 ], [ 100, 1, 2 ], [ 1, 1, 1 ], [ 100, 100, 2 ] ].each do |width, height, cities|
      it "answers a JSON preview of #{width} × #{height} with these dimensions" do
        preview_as_gm(settings.merge(width: width, height: height, cities: cities))

        expect(response).to have_http_status(:ok)
        body = response.parsed_body
        expect([ body["width"], body["height"] ]).to eq([ width, height ])
        expect(body["cells"].size).to eq(height)
        expect(body["cells"].map(&:size).uniq).to eq([ width ])
      end
    end
  end

  describe "Trello 55viUnDv, criteria 1 and 2: Étant donné un MJ dont la table demande 2 villes sur une carte " \
           "1 × 1 / Quand il demande un aperçu ou un enregistrement / Alors le serveur répond 422 avec " \
           "`field_errors[:cities]` et n'écrit rien (requêtes JSON de l'île)" do
    it "refuses a JSON preview of 2 cities on 1 × 1 with `field_errors.cities`, no draw returned, nothing written" do
      preview_as_gm(settings.merge(width: 1, height: 1, cities: 2))

      expect(response).to have_http_status(:unprocessable_content)
      expect(field_errors.to_h["cities"]).to be_an(Array).and(be_present)
      expect(response.parsed_body.keys).not_to include("seed", "cells")
      expect(MapState.where(party: party)).not_to exist
    end

    it "refuses a JSON generated save of 2 cities on 1 × 1 with `field_errors.cities`, no map written" do
      save_as_gm(settings.merge(mode: "generated", seed: 7, width: 1, height: 1, cities: 2))

      expect(response).to have_http_status(:unprocessable_content)
      expect(field_errors.to_h["cities"]).to be_an(Array).and(be_present)
      expect(MapState.where(party: party)).not_to exist
    end
  end

  describe "criterion 4: Étant donné le MJ qui retient un tirage ou la carte vierge / Quand l'enregistrement " \
           "réussit / Alors la carte enregistrée a les mêmes dimensions (requêtes JSON de l'île)" do
    it "saves the kept draw sent as JSON with the seed of the preview, same cells and dimensions" do
      preview_as_gm(settings.merge(width: 40, height: 30))
      preview = response.parsed_body

      post_json("/parties/#{party.id}/map", settings.merge(mode: "generated", seed: preview["seed"], width: 40, height: 30))

      expect(response).to have_http_status(:created)
      map = MapState.find_by!(party: party)
      expect([ map.width, map.height ]).to eq([ 40, 30 ])
      expect(map.cells).to eq(preview["cells"])
    end

    it "saves the blank grid sent as JSON with its dimensions" do
      save_as_gm(mode: "empty", width: 60, height: 40)

      expect(response).to have_http_status(:created)
      body = response.parsed_body
      expect([ body["width"], body["height"] ]).to eq([ 60, 40 ])
      expect(MapState.find_by!(party: party).attributes.values_at("width", "height")).to eq([ 60, 40 ])
    end
  end
end
