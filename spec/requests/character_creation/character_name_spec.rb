require "rails_helper"
require "json"

RSpec::Matchers.define_negated_matcher :not_change, :change unless RSpec::Matchers.method_defined?(:not_change)

# Acceptance (Trello GRKN6QQO "Nom de personnage saisi à la création de fiche
# et affiché sur le pion"), criteria 1, 4 and 5 through the real routes.
# Rule [TRANCHÉ] on 22/11/2026: at most 30 characters once the leading and
# trailing spaces are removed.
#
# Contract (extends spec/requests/character_creation/character_creation_spec.rb
# and spec/factories/characters.rb): `POST /parties/:party_id/characters`
# (JSON) reads the `name` parameter; a refused name answers 422 with
# `{ "errors": { "name": [ ... ] } }`; the pawn label of GmProjection.tokens /
# TableProjection.tokens is the character name.
RSpec.describe "Character name at the creation of a sheet", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include MapStateHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:other_table_player) { create_account(3).tap { |account| join(other_party, account, player_role) } }
  let!(:race) { create(:race, universe: party.universe) }
  let!(:job) { create(:job, universe: party.universe) }
  let!(:bonus) { create(:skill, name: "Climbing") }
  let!(:map) { build_map(party, start_points: [ [ 1, 1 ] ]).tap(&:save!) }
  let(:points) { { strength: 2, dexterity: 2, constitution: 2, intelligence: 0, wisdom: 0, charisma: 0 } }

  def sheet_params(name)
    params = { race_id: race.id, job_id: job.id, bonus_skill_id: bonus.id, points: points }
    name == :absent ? params : params.merge(name: name)
  end

  def create_sheet(name, target: party)
    post "/parties/#{target.id}/characters", params: sheet_params(name), as: :json
  end

  def player_sheet = Character.find_by(party_id: party.id, user_id: player.id)

  def name_errors = response.parsed_body.dig("errors", "name")

  def pawn_labels_of_gm = GmProjection.tokens(map.reload).map { |token| token[:label] }

  def pawn_labels_of(viewer) = TableProjection.tokens(map.reload, viewer).map { |token| token[:label] }

  describe "criterion 1: given a sheet without a name, with an empty name, with spaces only, or with 31 " \
           "characters or more once the edge spaces are removed, when the player submits it, then the server " \
           "refuses it (422) with a reason in clear and neither a sheet nor a pawn is created" do
    before { sign_in_via_form(email: player.email) }

    {
      "without a name parameter" => :absent,
      "with an empty name" => "",
      "with spaces only" => "      ",
      "with 31 characters" => "a" * 31,
      "with 31 characters once the edge spaces are removed" => "   #{'b' * 31}   ",
      "with a name sent as an array" => [ "Ysolde" ],
      "with a name sent as a hash" => { first: "Ysolde" }
    }.each do |label, name|
      it "refuses a sheet #{label} with 422 and a readable reason under the name key, creating no sheet nor pawn" do
        expect { create_sheet(name) }.to not_change(Character, :count).and not_change(TokenPosition, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(name_errors).to be_present
        expect(name_errors.join(" ")).not_to match(/translation missing/i)
      end
    end

    it "accepts the same submission once the name has 30 characters (boundary: 30 accepted, 31 refused)" do
      create_sheet("f" * 31)
      expect(response).to have_http_status(:unprocessable_content)

      expect { create_sheet("f" * 30) }.to change(Character, :count).by(1).and change(TokenPosition, :count).by(1)
      expect(response).to have_http_status(:created)
      expect(player_sheet.name).to eq("f" * 30)
    end

    it "accepts 30 characters after stripping although the raw value has more than 30 with its edge spaces" do
      create_sheet("    #{'g' * 30}    ")

      expect(response).to have_http_status(:created)
      expect(player_sheet.name).to eq("g" * 30)
    end
  end

  describe "criterion 4: given a player who creates his sheet with a valid name and edge spaces, when the sheet " \
           "is saved, then the name is kept without its edge spaces and the pawn of the character carries it as label" do
    before do
      player.update!(pseudo: "Compte de Lise")
      sign_in_via_form(email: player.email)
      create_sheet("   Ysolde la Grise  ")
    end

    it "saves the name without its edge spaces" do
      expect(response).to have_http_status(:created)
      expect(player_sheet.name).to eq("Ysolde la Grise")
    end

    it "labels the pawn with the character name in the game master view, never with the pseudo" do
      expect(pawn_labels_of_gm).to eq([ "Ysolde la Grise" ])
    end

    it "labels the pawn with the character name in the player view, never with the pseudo" do
      map.update!(published_at: Time.current)
      # Online, the player sees his own pawn through the fog of war.
      PartyPresence.register(party_id: party.id, kind: "party", user_id: player.id)

      expect(pawn_labels_of(player)).to eq([ "Ysolde la Grise" ])
      expect(JSON.generate(TableProjection.tokens(map.reload, player))).not_to include("Compte de Lise")
    end
  end

  describe "criterion 5: given a player of another table, when he asks for the sheet or the pawn of a character " \
           "that is not of his table, then the answer is a 404 and the name is disclosed nowhere" do
    let(:secret_name) { "Morgane des Brumes" }
    let!(:sheet) { create(:character, party: party, user: player).tap { |c| c.update_column(:name, secret_name) } }
    let!(:pawn) { TokenPosition.find_by!(character_id: sheet.id) }

    before { sign_in_via_form(email: other_table_player.email) }

    it "answers 404 to the reading of the sheet (« Ma fiche ») of that party, without the name" do
      get "/parties/#{party.id}/character", headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(secret_name)
    end

    it "answers 404 to the forged path of the sheet id, without the name" do
      get "/parties/#{party.id}/characters/#{sheet.id}", headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(secret_name)
    end

    it "answers 404 to a move of the pawn of that party, without the name and without moving it" do
      patch "/parties/#{party.id}/token_positions/#{pawn.id}", params: { x: 2, y: 2 }, as: :json

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(secret_name)
      expect([ pawn.reload.x, pawn.y ]).to eq([ 1, 1 ])
    end
  end
end
