require "rails_helper"

# Acceptance specs for Trello 55viUnDv « Villes impossibles à placer : refus en
# 422 au lieu d'une réduction silencieuse » (rule decided by the client on
# 22/11/2026).
#
# Capacity of a map: MapGen::Generator places every city on its own cell and
# lets the start point share a city cell when the grid is full, so a grid of
# width x height holds at most width * height cities (1 x 1: one city;
# 2 x 1: two cities). A request asking more cities than that is refused in 422,
# never reduced in silence.
#
# Contract asked of the developer (the ticket leaves the key free, the specs
# need a fixed place):
# - the refusal goes through the `field_errors` mechanism (Trello ZVuHzXsR):
#   `field_errors["cities"]` holds the message, also present in `errors`;
# - the message is written in config/locales/fr.yml under
#   `parties.map.errors` (any key, interpolation allowed), and is not the
#   « 0 to 2 » range message, which would be wrong for a value in the range.
RSpec.describe "Map of a party: cities that the grid cannot hold", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:json_headers) { { "ACCEPT" => "application/json", "CONTENT_TYPE" => "application/json" } }
  let(:settings) { { ambiance: "forest", density: 30 } }
  let(:too_many) { settings.merge(width: 1, height: 1, cities: 2) }

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:stranger) { create_account(3) }
  let!(:other_table_game_master) { create_account(4).tap { |account| join(other_party, account, gm_role) } }

  def post_json(path, params)
    post path, params: params.to_json, headers: json_headers
  end

  def preview(params) = post_json("/parties/#{party.id}/map_preview", params)

  def save_generated(params, seed: 4242) = post_json("/parties/#{party.id}/map", params.merge(mode: "generated", seed: seed))

  def json_body
    expect(response.media_type).to eq("application/json"), "expected JSON, got #{response.status} #{response.media_type}"
    response.parsed_body
  end

  def snapshot = MapState.order(:id).pluck(:id, :party_id, :width, :height, :cells, :start_points, :updated_at)

  def range_message = I18n.t("parties.map.errors.cities", max: MapGen::Generator::MAX_CITIES)

  # Messages of parties.map.errors as patterns (%{...} matches any text).
  def map_error_patterns
    I18n.t("parties.map.errors").values.grep(String).map do |template|
      Regexp.new("\\A#{Regexp.escape(template).gsub(/%\\\{\w+\\\}/, '.+')}\\z")
    end
  end

  def city_count(cells) = cells.flatten.count("city")

  # 422 refusing the cities with a French message of parties.map.errors.
  def expect_cities_refused
    expect(response).to have_http_status(:unprocessable_content)
    body = json_body
    messages = body.dig("field_errors", "cities")
    expect(messages).to be_an(Array).and(be_present)
    messages.each do |message|
      expect(map_error_patterns.any? { |pattern| pattern.match?(message) }).to be(true),
        "« #{message} » is not a message of parties.map.errors in config/locales/fr.yml"
    end
    expect(messages).not_to include(range_message)
    expect(body["errors"]).to include(*messages)
    expect(response.body).not_to match(/translation missing|ArgumentError|grid too small|ActiveRecord/i)
    body
  end

  describe "criterion 1: Étant donné un MJ dont la table demande 2 villes sur une carte 1 × 1 / Quand il demande un " \
           "aperçu / Alors le serveur répond 422 avec `field_errors[:cities]` (message de config/locales/fr.yml), ne " \
           "renvoie aucun tirage et n'écrit rien" do
    before { sign_in_via_form(email: game_master.email) }

    it "answers 422 with field_errors.cities, a French message of fr.yml, for 2 cities on a 1 × 1 preview" do
      preview(too_many)

      expect_cities_refused
    end

    it "returns no draw (no seed, dimensions nor cells) and writes nothing" do
      expect { preview(too_many) }.not_to change { snapshot }

      body = expect_cities_refused
      expect(body.keys).not_to include("seed", "width", "height", "cells", "start_points")
    end

    it "refuses as well a preview with an explicit seed (no draw reduced to one city)" do
      preview(too_many.merge(seed: 7))

      expect_cities_refused
    end

    it "refuses the cities only: the dimensions, ambiance and density keys stay out of field_errors" do
      preview(too_many)

      expect(expect_cities_refused["field_errors"].keys).to eq([ "cities" ])
    end
  end

  describe "criterion 2: Étant donné la même demande / Quand le MJ demande un enregistrement de la carte / Alors le " \
           "serveur répond 422 avec `field_errors[:cities]` et aucune carte n'est enregistrée pour la partie" do
    before { sign_in_via_form(email: game_master.email) }

    it "answers 422 with field_errors.cities for a generated save of 2 cities on a 1 × 1 grid" do
      save_generated(too_many)

      expect_cities_refused
    end

    it "saves no map for the party" do
      expect { save_generated(too_many) }.not_to change { snapshot }

      expect_cities_refused
      expect(MapState.where(party_id: party.id)).not_to exist
    end

    it "lets the game master save a possible map afterwards (the refusal leaves nothing behind)" do
      save_generated(too_many)
      expect_cities_refused

      save_generated(settings.merge(width: 30, height: 20, cities: 2))
      expect(response).to have_http_status(:created)
      expect(MapState.where(party_id: party.id).count).to eq(1)
    end
  end

  describe "criterion 2 (cloisonnement): the capacity refusal is only told to the game master of the table" do
    def expect_refusal_without_validation_details
      expect(response.status).to eq(404).or(eq(401)).or(eq(302)).or(eq(403))
      expect(response.body).not_to include("field_errors")
      expect(response.body).not_to include("cells")
    end

    { "joueur" => :player, "étranger" => :stranger, "MJ d'une autre table" => :other_table_game_master }.each do |label, who|
      it "refuses the preview and the save of 2 cities on 1 × 1 by a #{label} without field_errors, writing nothing" do
        sign_in_via_form(email: public_send(who).email)

        expect { preview(too_many) }.not_to change { snapshot }
        expect_refusal_without_validation_details
        expect { save_generated(too_many) }.not_to change { snapshot }
        expect_refusal_without_validation_details
      end
    end

    it "refuses the preview and the save of 2 cities on 1 × 1 by an anonymous visitor without field_errors" do
      expect { preview(too_many) }.not_to change { snapshot }
      expect_refusal_without_validation_details
      expect { save_generated(too_many) }.not_to change { snapshot }
      expect_refusal_without_validation_details
    end
  end

  describe "criterion 4: Étant donné un MJ qui demande 2 villes sur une carte 30 × 20 / Quand il demande un aperçu / " \
           "Alors la carte renvoyée contient 2 villes, sans réduction silencieuse ni erreur" do
    before { sign_in_via_form(email: game_master.email) }

    [ 1, 7, 4242 ].each do |seed|
      it "answers a 30 × 20 preview of 2 cities (seed #{seed}) with exactly 2 city cells" do
        preview(settings.merge(width: 30, height: 20, cities: 2, seed: seed))

        expect(response).to have_http_status(:ok)
        body = json_body
        expect(body).not_to include("errors", "field_errors")
        expect(city_count(body["cells"])).to eq(2)
      end
    end

    it "saves a 30 × 20 generated map with exactly 2 city cells" do
      save_generated(settings.merge(width: 30, height: 20, cities: 2))

      expect(response).to have_http_status(:created)
      expect(city_count(MapState.find_by!(party_id: party.id).cells)).to eq(2)
    end

    # Capacity bound: a grid holds as many cities as it has cells.
    [ [ 1, 1, 1 ], [ 2, 1, 2 ], [ 1, 2, 2 ], [ 1, 1, 0 ] ].each do |width, height, cities|
      it "accepts #{cities} cit#{cities == 1 ? 'y' : 'ies'} on a #{width} × #{height} grid and draws exactly that many" do
        preview(settings.merge(width: width, height: height, cities: cities, seed: 7))

        expect(response).to have_http_status(:ok)
        expect(city_count(json_body["cells"])).to eq(cities)
      end
    end
  end

  describe "criterion 5: Étant donné une demande dont le nombre de villes n'est pas un entier ou sort de 0 à 2 (ex. " \
           "« abc », 3) / Quand elle atteint l'aperçu ou l'enregistrement / Alors le serveur répond 422 avec " \
           "`field_errors`, jamais 500" do
    before { sign_in_via_form(email: game_master.email) }

    [ "abc", 3, -1, "1.5", 1.5, nil, [ 2 ], { "n" => 2 } ].each do |cities|
      it "answers 422 with field_errors.cities for cities #{cities.inspect} on a preview and on a save, writing nothing" do
        expect { preview(settings.merge(width: 30, height: 20, cities: cities)) }.not_to change { snapshot }
        expect(response).to have_http_status(:unprocessable_content)
        expect(json_body.dig("field_errors", "cities")).to be_an(Array).and(be_present)

        expect { save_generated(settings.merge(width: 30, height: 20, cities: cities)) }.not_to change { snapshot }
        expect(response).to have_http_status(:unprocessable_content)
        expect(json_body.dig("field_errors", "cities")).to be_an(Array).and(be_present)
      end
    end

    # The capacity check must not break on dimensions that are themselves invalid.
    [ { width: "abc", height: 1 }, { width: 1, height: nil }, { width: 0, height: 0 } ].each do |dimensions|
      it "answers 422 (never 500) for 2 cities with invalid dimensions #{dimensions.inspect}" do
        preview(settings.merge(dimensions).merge(cities: 2))
        expect(response).to have_http_status(:unprocessable_content)
        expect(json_body["field_errors"]).to be_a(Hash)

        save_generated(settings.merge(dimensions).merge(cities: 2))
        expect(response).to have_http_status(:unprocessable_content)
        expect(json_body["field_errors"]).to be_a(Hash)
      end
    end
  end
end
