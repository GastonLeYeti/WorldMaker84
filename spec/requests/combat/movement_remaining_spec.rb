require "rails_helper"
require "json"

# Acceptance: the cells left to move in the turn are computed by the server.
# The movement projection carries `remaining` (max - used, never negative),
# for the game master (every participant) and for the player concerned (under
# `me`, on request and on his personal stream). Contract:
# spec/support/combat_helpers.rb.
RSpec.describe "Remaining movement computed by the server", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:alia_pawn) { scene[:alia].token_position }

  before do
    fix_initiative_die
    scene[:alia].update!(vision_adjustment: 10)
    go_online(party, scene[:alia_user])
    sign_in_through_form(scene[:gm])
    start_combat(party, characters: [ scene[:alia], scene[:brom] ])
    sign_in_through_form(scene[:alia_user])
  end

  def move(x, y) = send_json(:patch, "/parties/#{party.id}/token_positions/#{alia_pawn.id}", { x: x, y: y })

  def alia_movement_for_gm
    sign_in_through_form(scene[:gm])
    participant_named(read_combat(party), "Alia")["movement"]
  end

  def alia_movement_for_alia
    sign_in_through_form(scene[:alia_user])
    read_combat(party).dig("me", "movement")
  end

  def last_personal_movement_of_alia
    stream = PlayerCombatChannel.stream_name(party.id, scene[:alia_user].id)
    events(stream, "combat_updated").last&.dig("combat", "me", "movement")
  end

  def last_gm_movement_of_alia
    combat = events(gm_stream_of(party), "combat_updated").last&.dig("combat")
    participant_named(combat, "Alia")["movement"]
  end

  describe "given a participant who already moved 2 cells out of 6" do
    before do
      clear_broadcasts
      move(3, 3)
    end

    it "gives remaining: 4 to the player in the move response" do
      expect(response).to have_http_status(:success)
      expect(response.parsed_body["movement"]).to include("used" => 2, "max" => 6, "remaining" => 4)
    end

    it "gives remaining: 4 to the player under `me` and on his personal stream" do
      expect(last_personal_movement_of_alia).to include("used" => 2, "remaining" => 4)
      expect(alia_movement_for_alia).to include("used" => 2, "remaining" => 4)
    end

    it "gives remaining: 4 to the game master, on request and on his stream" do
      expect(last_gm_movement_of_alia).to include("used" => 2, "remaining" => 4)
      expect(alia_movement_for_gm).to include("used" => 2, "remaining" => 4)
    end
  end

  describe "given a participant who moved all his cells" do
    it "gives remaining: 0 to the player and to the game master" do
      move(3, 3)
      move(3, 6)
      move(4, 7)

      expect(alia_movement_for_alia).to include("used" => 6, "remaining" => 0)
      expect(alia_movement_for_gm).to include("used" => 6, "remaining" => 0)
    end
  end

  describe "remaining is never negative" do
    it "gives remaining: 0 when the recorded movement exceeds the maximum" do
      CombatParticipant.find_by!(character_id: scene[:alia].id).update_column(:movement_used, 8)

      expect(alia_movement_for_alia).to include("used" => 8, "remaining" => 0)
      expect(alia_movement_for_gm).to include("used" => 8, "remaining" => 0)
    end
  end

  it "computes remaining from the stored counter, whatever the client sends" do
    send_json(:patch, "/parties/#{party.id}/token_positions/#{alia_pawn.id}", { x: 3, y: 3, remaining: 6 })

    expect(alia_movement_for_alia).to include("used" => 2, "remaining" => 4)
  end
end
