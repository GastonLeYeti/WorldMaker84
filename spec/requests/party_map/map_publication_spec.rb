require "rails_helper"
require "json"

# Acceptance (Trello ULioS5NQ "Publication explicite de la carte"), criteria
# 1 (HTTP side), 2, 4 and 5. Contract at the top of
# spec/support/map_publication_helpers.rb. The maps are created by factory,
# never through the saving route of another ticket.
RSpec.describe "Publishing the map of a party", :map_publication, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { gm_of_party(party) }
  let!(:player) { player_of_party(party) }
  let!(:other_table_gm) { gm_of_party(other_party) }
  let!(:other_table_player) { player_of_party(other_party) }
  let!(:stranger) { create(:user) }
  let!(:map) { unpublished_map_for(party) }

  around { |example| with_forgery_protection { example.run } }

  def expect_still_unpublished = expect(published_now?(map)).to be(false)

  def publication_messages(stream)
    broadcasts(stream).map { |raw| JSON.parse(raw) }.select { |message| message["event"] == "map_published" }
  end

  describe "criterion 1 (HTTP): given an unpublished map, a player of the party reading the map by HTTP, " \
           "even through a forged URL, receives no map data (no dimensions, terrain, walls, cities, " \
           "start point nor pawns)" do
    before do
      character = create(:character, party: party, user: player)
      create(:token_position, map_state: map, character: character, x: 0, y: 0)
      sign_in_through_form(player)
    end

    # +text+: also scan the raw body (a page of the application). Not done on a
    # refused forged URL: the test error page echoes the requested path.
    def expect_no_map_data_in_body(text: true)
      expect(response.body).not_to match(MapPublicationHelpers::MAP_DATA_MARKERS) if text
      parsed = begin
        JSON.parse(response.body)
      rescue JSON::ParserError
        nil
      end
      expect(deep_keys(parsed) & MapPublicationHelpers::MAP_DATA_KEYS).to be_empty if parsed
    end

    it "carries no map data in the Partie tab of the player" do
      get "/parties/#{party.id}/partie"

      expect(response).to have_http_status(:success)
      expect_no_map_data_in_body
    end

    it "carries no map data nor pawn in the sheet of the player (JSON)" do
      get "/parties/#{party.id}/character", headers: { "ACCEPT" => "application/json" }

      expect_no_map_data_in_body
    end

    %w[/map /map.json /map/publish /map_state /partie-mj].each do |suffix|
      it "gives no map data to the player on the forged URL GET /parties/:id#{suffix}" do
        get "/parties/#{party.id}#{suffix}", headers: { "ACCEPT" => "application/json" }

        expect(response).not_to have_http_status(:success)
        expect_no_map_data_in_body(text: false)
        expect(response.body).not_to include("\"cells\"", "&quot;cells&quot;")
      end
    end
  end

  describe "criterion 2: a player of the party, the game master of another party and a visitor sending " \
           "« publier la carte » are refused (player refused, other game master 404, visitor redirected " \
           "to sign-in), the map stays unpublished; a request without a valid CSRF token is refused" do
    it "redirects a visitor to the sign-in page and keeps the map unpublished" do
      post_publish(party, json: false, signed_in: false)

      expect(response).to redirect_to("/users/sign_in")
      expect_still_unpublished
    end

    it "gives the game master of another party a 404 and keeps the map unpublished" do
      sign_in_through_form(other_table_gm)
      post_publish(party)

      expect(response).to have_http_status(:not_found)
      expect_still_unpublished
    end

    it "refuses a player of the party (404, the table does not reveal its game master's rights)" do
      sign_in_through_form(player)
      post_publish(party)

      expect(response).to have_http_status(:not_found)
      expect_still_unpublished
    end

    it "gives a stranger a 404 and keeps the map unpublished" do
      sign_in_through_form(stranger)
      post_publish(party)

      expect(response).to have_http_status(:not_found)
      expect_still_unpublished
    end

    it "gives a player of another party a 404 and keeps the map unpublished" do
      sign_in_through_form(other_table_player)
      post_publish(party)

      expect(response).to have_http_status(:not_found)
      expect_still_unpublished
    end

    it "answers an unknown party like a foreign one (404) for the game master of another party" do
      sign_in_through_form(other_table_gm)
      post_publish(Party.new(id: party.id + 1_000_000))

      expect(response).to have_http_status(:not_found)
    end

    it "refuses the game master's request without a CSRF token and keeps the map unpublished" do
      sign_in_through_form(game_master)
      post_publish(party, token: :none)

      expect(response).not_to have_http_status(:success)
      expect_still_unpublished
    end

    it "refuses the game master's request with a forged CSRF token and keeps the map unpublished" do
      sign_in_through_form(game_master)
      post_publish(party, token: "forged-token")

      expect(response).not_to have_http_status(:success)
      expect_still_unpublished
    end

    it "lets the game master of the party publish (2xx)" do
      sign_in_through_form(game_master)
      post_publish(party)

      expect(response).to have_http_status(:success)
      expect(published_now?(map)).to be(true)
    end

    it "publishes only the map of the URL party, never the map of another party the game master plays in" do
      other_map = unpublished_map_for(other_party)
      create(:party_membership, :player, party: other_party, user: game_master)
      sign_in_through_form(game_master)
      post_publish(other_party)

      expect(response).to have_http_status(:not_found)
      expect(published_now?(other_map)).to be(false)
      expect_still_unpublished
    end

    it "broadcasts nothing when the publication is refused" do
      sign_in_through_form(player)
      post_publish(party)

      expect(broadcasts(table_stream_of(party))).to be_empty
      expect(broadcasts(gm_stream_of(party))).to be_empty
    end
  end

  describe "criterion 4: when the game master publishes an unpublished map, the map is published, a " \
           "publication message is broadcast on the party channel and the player receives the map state " \
           "filtered for his role" do
    before { sign_in_through_form(game_master) }

    it "marks the map as published at the time of the request" do
      travel_to(Time.utc(2026, 11, 21, 15, 0, 0)) { post_publish(party) }

      expect(published_now?(map)).to be(true)
      expect(MapState.find(map.id).published_at).to eq(Time.utc(2026, 11, 21, 15, 0, 0))
    end

    it "broadcasts exactly one publication message on the table stream of the party" do
      post_publish(party)

      expect(publication_messages(table_stream_of(party)).size).to eq(1)
    end

    it "carries the player view of the map (TableProjection) in the publication message" do
      post_publish(party)

      message = publication_messages(table_stream_of(party)).first
      expect(message.fetch("map")).to eq(JSON.parse(JSON.generate(TableProjection.map_state(map.reload))))
    end

    it "never carries the start point, an e-mail or a model internal on the table stream" do
      post_publish(party)

      payload = broadcasts(table_stream_of(party)).join
      expect(payload).not_to match(/start|"(email|party_id|created_at|updated_at|published_at)"/)
      [ game_master, player ].each { |user| expect(payload).not_to include(user.email) }
    end

    it "broadcasts nothing on the streams of another party" do
      post_publish(party)

      expect(broadcasts(table_stream_of(other_party))).to be_empty
      expect(broadcasts(gm_stream_of(other_party))).to be_empty
    end
  end

  describe "criterion 5: when the game master publishes an already published map, the answer is a " \
           "success without effect: still published, no second publication broadcast" do
    before do
      map.update_columns(published_at: Time.utc(2026, 11, 1, 9, 0, 0))
      sign_in_through_form(game_master)
    end

    it "answers with a success and keeps the first publication time" do
      travel_to(Time.utc(2026, 11, 21, 15, 0, 0)) { post_publish(party) }

      expect(response).to have_http_status(:success)
      expect(MapState.find(map.id).published_at).to eq(Time.utc(2026, 11, 1, 9, 0, 0))
    end

    it "broadcasts nothing on any stream of the party" do
      post_publish(party)

      expect(broadcasts(table_stream_of(party))).to be_empty
      expect(broadcasts(gm_stream_of(party))).to be_empty
    end

    it "broadcasts a single publication message over two publications in a row" do
      map.update_columns(published_at: nil)
      post_publish(party)
      post_publish(party)

      expect(response).to have_http_status(:success)
      expect(publication_messages(table_stream_of(party)).size).to eq(1)
    end
  end
end
