require "rails_helper"
require "json"

# Acceptance (Trello YcQr9wZu "Écran : bouton « Publier aux joueurs » de la
# carte du MJ et statut « non publiée » visible"), server side: what the page
# of the Carte tab hands to the map island. The island itself is covered by
# app/frontend/components/MapPublication.test.jsx (Vitest).
#
# Contract asked of the developer, on top of the one of the map island page
# (spec/requests/map_tab/map_tab_spec.rb, Trello PWjNILfU). The ticket leaves
# the names free, the specs need fixed ones:
# - the props of `[data-island="map"]` carry `mapPublished` for the game
#   master only: a boolean read from MapState#published? on the server (false
#   when the map is not published, and when the party has no map yet). The
#   key is absent from a player's props: a player is never told anything
#   about the publication (an unpublished map must not even be hinted at);
# - the labels of the publication live in config/locales/fr.yml and reach the
#   island under `labels.publication`: `action` ("Publier aux joueurs"),
#   `consequence` (says that the map will become visible to the players),
#   `unpublished` ("Non publiée") and `published` ("Publiée"). The plank
#   CarteEditeur.dc.html writes "Non publié", the ticket "Non publiée": both
#   spellings are accepted here;
# - the publication itself is the existing route POST
#   /parties/:party_id/map/publish (Trello ULioS5NQ, HTTP + CSRF).
RSpec.describe "Carte tab: publication state and « Publier aux joueurs » handed to the island", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  # Publication words: the button, the badge in either spelling ("publier" itself excluded).
  def publication_text = /Publier aux joueurs|publiée?(?![[:alpha:]])/i

  let(:party) { create(:party, :ready, name: "La Marche des Neuf Portes") }
  let(:other_party) { create(:party, :ready, name: "Table voisine") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let(:other_table_player) { create_account(3).tap { |account| join(other_party, account, player_role) } }
  let(:published_at) { nil }
  let!(:map) do
    cells = Array.new(15) { Array.new(20, "empty") }.tap { |rows| rows[0][3] = "wall" }
    create(:map_state, party: party, width: 20, height: 15, cells: cells, start_points: [ [ 1, 1 ] ],
                       published_at: published_at)
  end
  let!(:pawn) do
    create(:token_position, map_state: map, character: create(:character, party: party, user: player), x: 0, y: 2)
  end

  def map_tab_path(for_party = party, role = :gm)
    path = TabRegistry.find(:map, role)&.path_for(for_party)
    raise "the entry `map` of TabRegistry has no page for #{role} (feature absent: map island not merged)" if path.nil?

    path
  end

  # A fresh session per account: Devise keeps a signed-in session otherwise.
  def visit_as(account, for_party = party)
    reset!
    sign_in_via_form(email: account.email)
    get map_tab_path(for_party)
  end

  def document = Nokogiri::HTML(response.body)

  def island_props
    element = document.at_css('[data-island="map"]')
    raise "no [data-island=\"map\"] element in the page" if element.nil?

    JSON.parse(element["data-island-props"].to_s)
  end

  # Text a user sees: the page without the serialized props of the islands.
  def visible_text
    page = document
    page.css("[data-island-props]").each { |node| node.remove_attribute("data-island-props") }
    page.css("script, style").each(&:remove)
    page.at_css("body")&.text.to_s
  end

  def publication_labels = island_props.dig("labels", "publication")

  describe "criterion 1: Étant donné une carte non publiée / Quand un joueur de la table ouvre l'onglet Carte / " \
           "Alors il ne voit ni bouton « Publier aux joueurs », ni badge de publication, ni aucune case de la " \
           "carte, mais l'état vide explicite, et le HTML reçu ne contient aucune donnée de carte" do
    it "serves the player a page whose HTML holds no map data at all" do
      visit_as(player)

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to match(MapPublicationHelpers::MAP_DATA_MARKERS)
    end

    it "never tells the player the publication state (no mapPublished key in his props)" do
      visit_as(player)

      expect(island_props["role"]).to eq("player")
      expect(island_props).not_to have_key("mapPublished")
    end

    it "shows the player neither the « Publier aux joueurs » button nor a publication badge" do
      visit_as(player)

      expect(visible_text).not_to match(publication_text)
      expect(document.css("button").map(&:text).join(" ")).not_to match(/publier/i)
    end

    it "answers 404 to a player of another table who forges the party id, with no publication state" do
      visit_as(other_table_player)

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("mapPublished")
      expect(response.body).not_to match(MapPublicationHelpers::MAP_DATA_MARKERS)
    end
  end

  describe "criterion 2: Étant donné une carte non publiée / Quand le MJ ouvre la vue MJ de la carte / Alors le " \
           "badge « Non publiée » et le bouton « Publier aux joueurs » sont affichés, avec la conséquence écrite" do
    it "hands the game master mapPublished false, read on the server" do
      visit_as(game_master)

      expect(response).to have_http_status(:ok)
      expect(island_props["role"]).to eq("gm")
      expect(island_props["mapPublished"]).to be(false)
    end

    it "ignores a publication state forged in the query string" do
      visit_as(game_master)
      get map_tab_path, params: { mapPublished: true, props: { mapPublished: true } }

      expect(island_props["mapPublished"]).to be(false)
    end

    it "hands the game master the badge, button and consequence texts" do
      visit_as(game_master)

      expect(publication_labels).to include("action", "consequence", "unpublished", "published")
      expect(publication_labels["consequence"]).to match(/visible/i).and(match(/joueurs/i))
    end
  end

  describe "criterion 3: Étant donné le MJ sur sa carte non publiée / Quand il clique sur « Publier aux joueurs » " \
           "/ Alors le badge passe à « Publiée » et le bouton disparaît" do
    it "hands mapPublished true to the game master once the map has been published through the HTTP action" do
      reset!
      sign_in_via_form(email: game_master.email)
      post "/parties/#{party.id}/map/publish", headers: { "ACCEPT" => "application/json" }
      expect(response).to have_http_status(:success)

      get map_tab_path
      expect(island_props["mapPublished"]).to be(true)
    end
  end

  describe "criterion 4: Étant donné une carte publiée / Quand un joueur de la table ouvre l'onglet Carte / Alors " \
           "la grille s'affiche (état filtré par le serveur), sans badge ni bouton de publication" do
    let(:published_at) { Time.utc(2026, 11, 1, 9, 0, 0) }

    it "mounts the island for the player without any publication state nor publication control" do
      visit_as(player)

      expect(response).to have_http_status(:ok)
      expect(island_props["role"]).to eq("player")
      expect(island_props).not_to have_key("mapPublished")
      expect(visible_text).not_to match(publication_text)
    end

    it "hands mapPublished true to the game master" do
      visit_as(game_master)

      expect(island_props["mapPublished"]).to be(true)
    end
  end

  describe "criterion 5: Étant donné la vue MJ rendue / Quand on la compare à la planche CarteEditeur.dc.html / " \
           "Alors libellés du badge et du bouton conformes à la planche (dans config/locales/fr.yml)" do
    it "takes the publication labels from config/locales/fr.yml, worded as the plank" do
      expect(I18n.t("map_tabs.show.island.publication.action", locale: :fr)).to eq("Publier aux joueurs")
      expect(I18n.t("map_tabs.show.island.publication.unpublished", locale: :fr)).to match(/\ANon publiée?\z/)
      expect(I18n.t("map_tabs.show.island.publication.published", locale: :fr)).to match(/\APubliée?\z/)
    end

    it "hands the island exactly the texts of the locale file" do
      visit_as(game_master)

      expect(publication_labels).to eq(I18n.t("map_tabs.show.island.publication", locale: :fr).deep_stringify_keys)
    end
  end
end
