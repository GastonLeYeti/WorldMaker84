require "rails_helper"
require "json"

# Acceptance (Trello S2EBNm0Q), criterion 2: isolation matrix on both roll
# routes (anonymous, stranger, player of another table, player, game master),
# plus the redirection of an anonymous visitor to the sign-in page.
RSpec.describe "Dice roll isolation", :dice_roll_action, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { gm_of_party(party) }
  let!(:player) { player_of_party(party) }
  let!(:other_table_gm) { gm_of_party(other_party) }
  let!(:other_table_player) { player_of_party(other_party) }
  let!(:stranger) { create(:user) }

  around { |example| with_forgery_protection { example.run } }

  routes = {
    "virtual roll" => [ :roll_path, -> { virtual_body } ],
    "physical entry" => [ :physical_roll_path, -> { physical_body(dice: [ [ 20, 14 ] ]) } ]
  }

  routes.each do |label, (path_helper, body)|
    describe "a #{label}" do
      let(:path) { public_send(path_helper, party) }
      let(:payload) { instance_exec(&body) }

      before { script_dice(*Array.new(10, 7)) }

      def expect_refused_without_effect
        expect(DiceRoll.count).to eq(0)
        expect(all_broadcasts).to be_empty
      end

      it "sends an anonymous visitor to the sign-in page (navigational request), nothing saved or broadcast" do
        post_roll(path, payload, json: false, signed_in: false)

        expect(response).to redirect_to("/users/sign_in")
        expect_refused_without_effect
      end

      it "answers an anonymous JSON request with 401, nothing saved or broadcast" do
        post_roll(path, payload, signed_in: false)

        expect(response).to have_http_status(:unauthorized)
        expect_refused_without_effect
      end

      { "a stranger" => :stranger, "a player of another table" => :other_table_player,
        "the game master of another table" => :other_table_gm }.each do |label, who|
        it "answers 404 to #{label} forging the request, nothing saved or broadcast" do
          sign_in_through_form(public_send(who))
          post_roll(path, payload)

          expect(response).to have_http_status(:not_found)
          expect_refused_without_effect
        end
      end

      it "answers 404 for an unknown party" do
        sign_in_through_form(player)
        post_roll(path.sub(party.id.to_s, "0"), payload)

        expect(response).to have_http_status(:not_found)
        expect_refused_without_effect
      end

      it "refuses a request without a CSRF token, nothing saved or broadcast" do
        sign_in_through_form(player)
        post_roll(path, payload, token: :none)

        expect(response.status).to be >= 400
        expect_refused_without_effect
      end

      %i[player game_master].each do |member|
        it "accepts the #{member} of the party (201), saved once in the party of the URL" do
          sign_in_through_form(public_send(member))
          post_roll(path, payload)

          expect(response).to have_http_status(:created)
          expect(DiceRoll.count).to eq(1)
          expect(DiceRoll.last.party_id).to eq(party.id)
          expect(DiceRoll.last.user_id).to eq(public_send(member).id)
        end
      end

      it "ignores a forged party or author in the body: the roll belongs to the URL party and the signed-in user" do
        sign_in_through_form(player)
        post_roll(path, payload.merge(party_id: other_party.id, user_id: game_master.id))

        expect(response).to have_http_status(:created)
        expect(DiceRoll.last.party_id).to eq(party.id)
        expect(DiceRoll.last.user_id).to eq(player.id)
        expect(roll_events(table_stream_of(other_party))).to be_empty
        expect(roll_events(gm_stream_of(other_party))).to be_empty
      end
    end
  end
end
