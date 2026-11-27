require "rails_helper"
require "json"

# Acceptance (Trello PWjNILfU "Île React de la carte : rendu de la grille et
# des pions (react-konva) alimenté par le canal de la partie, onglet Carte"),
# server side: the page of the Carte tab that mounts the island. The island
# itself is covered by app/frontend/components/MapIsland.test.jsx (Vitest).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - the page is declared in the tab registry: the single entry `map` (roles gm
#   and player) carries `page: ->(party) { path }`, the same path for both
#   roles (TabRegistry.find(:map, role).path_for(party)); the route itself is
#   the developer's choice. It is an HTML page of the party shell
#   (PartyShellController, `shell_tab :map`);
# - it holds one element `[data-island="map"]` whose `data-island-props` is a
#   JSON object with `partyId` (the id of the party of the URL), `role`
#   ("gm" or "player", read from PartyMembership, never from the request) and
#   `labels` (texts of config/locales/fr.yml);
# - the map and its pawns reach the island through the initial state of
#   PartyChannel only (Trello lIJwq10p): the page never serializes the grid,
#   the start point nor the pawns (no `cells`, `start_points` nor `tokens` key
#   in the props), so an unpublished map never reaches a player's page;
# - the page carries the CSRF meta tag (read by the island at each move), the
#   Action Cable meta tag and the Vite entry point `application`;
# - no e-mail address of any member anywhere in the page;
# - a foreign party is a 404 with no data of the party; a visitor is sent to
#   the sign-in page ([OBLIGATOIRE] isolation matrix, docs/strategie-tests.md).
RSpec.describe "Carte tab of a party (React map island page)", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  MAP_DATA_KEYS = %w[cells start_points tokens].freeze

  def map_tab_path(for_party, role = :gm)
    path = TabRegistry.find(:map, role)&.path_for(for_party)
    raise "the entry `map` of TabRegistry has no page for #{role} (feature absent)" if path.nil?

    path
  end

  # Grid of +width+ x +height+ empty cells with the given [x, y] => kind marks.
  def cells_with(width, height, marks)
    empty = MapState::CELL_KINDS.map(&:to_s).find { |key| key.match?(/empty|vide/) }
    Array.new(height) { Array.new(width) { empty } }.tap do |rows|
      marks.each { |(x, y), kind| rows[y][x] = kind }
    end
  end

  def island_element
    Nokogiri::HTML(response.body).at_css('[data-island="map"]')
  end

  def island_props
    element = island_element
    raise "no [data-island=\"map\"] element in the page" if element.nil?

    JSON.parse(element["data-island-props"].to_s)
  end

  # Keys of a JSON value, at any depth.
  def deep_keys(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { |item| deep_keys(item) }
    when Array then value.flat_map { |item| deep_keys(item) }
    else []
    end
  end

  def deep_strings(value)
    case value
    when Hash then value.values.flat_map { |item| deep_strings(item) }
    when Array then value.flat_map { |item| deep_strings(item) }
    when String then [ value ]
    else []
    end
  end

  # Every string translation of the French locale.
  def french_texts
    I18n.backend.send(:init_translations) unless I18n.backend.initialized?
    deep_strings(I18n.backend.send(:translations).fetch(:fr)).to_set
  end

  describe "isolation of the page", :aggregate_failures do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :get }
      let(:path_for_party) { ->(for_party) { map_tab_path(for_party) } }
    end
  end

  context "with a party, its map and two pawns" do
    let(:party) { create(:party, :ready, name: "La Marche des Neuf Portes") }
    let(:other_party) { create(:party, :ready, name: "Table voisine Oubliée") }
    let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
    let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
    let!(:fellow) { create_account(3).tap { |account| join(party, account, player_role) } }
    let(:stranger) { create_account(4) }
    let(:other_table_player) { create_account(5).tap { |account| join(other_party, account, player_role) } }
    let(:other_table_game_master) { create_account(6).tap { |account| join(other_party, account, gm_role) } }
    let(:published) { true }
    let!(:map) do
      cells = cells_with(20, 15, { [ 3, 0 ] => "wall", [ 3, 1 ] => "wall", [ 10, 7 ] => "city",
                                   [ 12, 9 ] => "building", [ 5, 5 ] => "terrain" })
      create(:map_state, party: party, width: 20, height: 15, cells: cells, start_points: [ [ 1, 1 ] ],
                         published_at: published ? Time.utc(2026, 11, 1, 9, 0, 0) : nil)
    end
    let!(:pawns) do
      [ [ player, 0, 2 ], [ fellow, 6, 6 ] ].map do |user, x, y|
        create(:token_position, map_state: map, character: create(:character, party: party, user: user), x: x, y: y)
      end
    end
    let(:members) { [ game_master, player, fellow ] }

    # A fresh session per account: Devise keeps a signed-in session otherwise.
    def visit_as(account, for_party = party)
      reset!
      sign_in_via_form(email: account.email)
      get map_tab_path(for_party)
    end

    it "declares the page of the map entry of the registry, with the same path for the game master and the player" do
      expect(map_tab_path(party, :gm)).to be_present
      expect(map_tab_path(party, :player)).to eq(map_tab_path(party, :gm))
    end

    {
      "étranger" => :stranger, "joueur d'une autre table" => :other_table_player,
      "MJ d'une autre table" => :other_table_game_master
    }.each do |profile, account_name|
      it "answers 404 to the #{profile} and serves no map data (no island, no member, no party name)" do
        visit_as(public_send(account_name))

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include('data-island="map"')
        expect(response.body).not_to include(party.name)
        members.each { |member| expect(response.body).not_to include(member.pseudo) }
      end
    end

    it "redirects the anonymous visitor to the sign-in page without serving the island" do
      get map_tab_path(party)

      expect(response).to have_http_status(:redirect)
      expect(response.location).to include("/users/sign_in")
      expect(response.body).not_to include('data-island="map"')
    end

    it "mounts the map island for the game master, with the party and the role gm read from the membership" do
      visit_as(game_master)

      expect(response).to have_http_status(:ok)
      expect(island_props["partyId"].to_s).to eq(party.id.to_s)
      expect(island_props["role"]).to eq("gm")
    end

    it "mounts the same map island for a player, with the role player" do
      visit_as(player)

      expect(response).to have_http_status(:ok)
      expect(island_props["partyId"].to_s).to eq(party.id.to_s)
      expect(island_props["role"]).to eq("player")
    end

    it "ignores a role forged in the query string" do
      visit_as(player)
      get map_tab_path(party), params: { role: "gm", props: { role: "gm" } }

      expect(island_props["role"]).to eq("player")
    end

    it "takes every label of the island from config/locales/fr.yml" do
      visit_as(game_master)

      labels = deep_strings(island_props["labels"])
      expect(labels).not_to be_empty
      expect(labels - french_texts.to_a).to eq([])
    end

    it "carries the CSRF meta tag, the Action Cable meta tag and the Vite entry point of the island" do
      reset!
      sign_in_via_form(email: player.email)
      # The CSRF meta tag is only rendered when forgery protection is on.
      with_forgery_protection { get map_tab_path(party) }

      document = Nokogiri::HTML(response.body)
      expect(document.at_css('meta[name="csrf-token"]')&.[]("content")).to be_present
      expect(document.at_css('meta[name="action-cable-url"]')).not_to be_nil
      expect(document.css("script[src]").map { |script| script["src"] }).to include(a_string_matching(/application/))
    end

    it "shows the Carte tab in the rail of the game master and of the player, linking to the page" do
      [ game_master, player ].each do |account|
        visit_as(account)
        hrefs = Nokogiri::HTML(response.body).css("a[href]").map { |link| link["href"] }

        expect(hrefs).to include(map_tab_path(party)), "no link to the Carte tab for #{account.pseudo}"
      end
    end

    it "never exposes the e-mail address of a member, to the game master or to a player" do
      [ game_master, player ].each do |account|
        visit_as(account)

        members.each { |member| expect(response.body).not_to include(member.email) }
      end
    end

    it "never serializes the grid, the start point nor the pawns in the page of the game master (channel only)" do
      visit_as(game_master)

      expect(deep_keys(island_props) & MAP_DATA_KEYS).to eq([])
      expect(response.body).not_to include("start_points")
    end

    context "when the map is not published" do
      let(:published) { false }

      it "serves the page to a player without any map data nor pawn (the island stays empty)" do
        visit_as(player)

        expect(response).to have_http_status(:ok)
        expect(deep_keys(island_props) & MAP_DATA_KEYS).to eq([])
        expect(response.body).not_to include("start_points")
      end

      it "still serves the page to the game master, who receives his map through the channel" do
        visit_as(game_master)

        expect(response).to have_http_status(:ok)
        expect(island_props["role"]).to eq("gm")
      end
    end
  end
end
