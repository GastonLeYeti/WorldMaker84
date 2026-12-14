require "rails_helper"
require "json"

# Acceptance (dice in the party, server side, criterion 1): the history of a
# party is served as JSON by GET /parties/:party_id/dice_rolls (route `dice_rolls`
# already used by POST): the 20 latest rolls of that party only, oldest first,
# each one exactly as DiceRollProjection.call builds it; loaded through the
# scoped party (404 outside the table); no e-mail anywhere.
RSpec.describe "Dice history of a party", :dice_roll_action, type: :request do
  include AccountsHelpers

  def history_path(for_party) = "/parties/#{for_party.id}/dice_rolls"

  def get_history(path)
    get path, headers: { "ACCEPT" => "application/json" }
  end

  def as_json(roll) = JSON.parse(DiceRollProjection.call(roll).to_json)

  describe "isolation of the route", :aggregate_failures do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :get }
      let(:request_format) { :json }
      let(:path_for_party) { ->(for_party) { history_path(for_party) } }
    end
  end

  context "with a table that rolled more than 20 times" do
    let(:party) { create(:party, :ready) }
    let(:other_party) { create(:party, :ready) }
    let!(:game_master) { gm_of_party(party) }
    let!(:player) { player_of_party(party) }
    let!(:rolls) do
      Array.new(25) do |index|
        author = index.even? ? game_master : player
        create(:dice_roll, party: party, user: author, created_at: Time.utc(2026, 12, 1, 20, 0, 0) + index.minutes)
      end
    end
    let!(:foreign_roll) { create(:dice_roll, party: other_party, created_at: Time.utc(2026, 12, 2, 20, 0, 0)) }

    before { sign_in_through_form(player) }

    it "answers the 20 latest rolls of the party, oldest first, in the projection format" do
      get_history(history_path(party))

      expect(response).to have_http_status(:ok)
      expect(json_body).to eq(rolls.last(20).map { |roll| as_json(roll) })
    end

    it "never mixes in the rolls of another table" do
      get_history(history_path(party))

      expect(json_body.map { |entry| entry["id"] }).not_to include(foreign_roll.id)
    end

    it "keeps physical entries in the same history" do
      physical = create(:dice_roll, :physical, party: party, user: player, created_at: Time.utc(2026, 12, 3, 20, 0, 0))
      get_history(history_path(party))

      expect(json_body.last).to eq(as_json(physical))
    end

    it "answers an empty list for a table that never rolled" do
      empty = create(:party, :ready)
      member = player_of_party(empty)
      reset!
      sign_in_through_form(member)
      get_history(history_path(empty))

      expect(response).to have_http_status(:ok)
      expect(json_body).to eq([])
    end

    it "exposes no e-mail address nor readable identifier of any member" do
      get_history(history_path(party))

      [ game_master, player ].each do |member|
        expect(response.body).not_to include(member.email)
        expect(response.body).not_to include(member.email.split("@").first)
      end
      expect(response.body).not_to match(/[\w.+-]+@[\w-]+\.[\w.]+/)
    end

    it "answers 404 under the URL of a party the user does not belong to" do
      get_history(history_path(other_party))

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(foreign_roll.id.to_s)
    end
  end
end
