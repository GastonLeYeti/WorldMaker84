require "rails_helper"
require "json"

# Acceptance (combat, server side), section 5 "Déplacement en combat": during a
# combat a player moves his pawn only during the turn of his character, within
# 6 cells per turn (grid distance, diagonal = 1); the « n / 6 cases » counter
# is computed by the server; the game master has no limit; outside combat
# nothing changes. Contract: spec/support/combat_helpers.rb.
#
# Alia (Dexterity 14) plays before Brom (Dexterity 10). Alia is online with a
# large vision (adjustment +10), so that every cell left of the wall is
# visible to her and a refusal can only come from the combat rules.
RSpec.describe "Movement during combat", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:alia_pawn) { scene[:alia].token_position }

  before do
    fix_initiative_die
    scene[:alia].update!(vision_adjustment: 10)
    go_online(party, scene[:alia_user])
  end

  def move(pawn, x, y) = send_json(:patch, "/parties/#{party.id}/token_positions/#{pawn.id}", { x: x, y: y })

  def cell_of(pawn) = TokenPosition.find(pawn.id).then { |fresh| [ fresh.x, fresh.y ] }

  def start_alia_and_brom
    sign_in_through_form(scene[:gm])
    start_combat(party, characters: [ scene[:alia], scene[:brom] ])
  end

  def next_turn_as_gm
    sign_in_through_form(scene[:gm])
    send_json(:post, combat_path(party, "/next_turn"))
  end

  def movement_seen_by_alia
    sign_in_through_form(scene[:alia_user])
    read_combat(party).dig("me", "movement")
  end

  describe "section 5: during her character's turn, a player moves within 6 cells (diagonal = 1)" do
    before do
      start_alia_and_brom
      sign_in_through_form(scene[:alia_user])
    end

    it "accepts a diagonal move of 2 cells and counts 2 / 6" do
      move(alia_pawn, 3, 3)

      expect(response).to have_http_status(:success)
      expect(cell_of(alia_pawn)).to eq([ 3, 3 ])
      expect(movement_seen_by_alia).to eq("used" => 2, "max" => 6, "remaining" => 4)
    end

    it "adds up the moves of the turn up to exactly 6 cells" do
      move(alia_pawn, 3, 3)
      move(alia_pawn, 3, 6)
      move(alia_pawn, 4, 7)

      expect(response).to have_http_status(:success)
      expect(cell_of(alia_pawn)).to eq([ 4, 7 ])
      expect(movement_seen_by_alia).to eq("used" => 6, "max" => 6, "remaining" => 0)
    end

    it "refuses a move beyond 6 cells in the turn (422), the pawn stays and the counter is unchanged" do
      move(alia_pawn, 3, 3)
      move(alia_pawn, 3, 6)
      move(alia_pawn, 4, 7)
      clear_broadcasts
      move(alia_pawn, 5, 7)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to be_an(Array).and(be_present)
      expect(cell_of(alia_pawn)).to eq([ 4, 7 ])
      expect(movement_seen_by_alia).to eq("used" => 6, "max" => 6, "remaining" => 0)
    end

    it "refuses a single move of 7 cells (422)" do
      alia_pawn.update_columns(x: 1, y: 0)
      move(alia_pawn, 1, 7)

      expect(response).to have_http_status(:unprocessable_content)
      expect(cell_of(alia_pawn)).to eq([ 1, 0 ])
    end

    it "broadcasts nothing for a refused move" do
      alia_pawn.update_columns(x: 1, y: 0)
      clear_broadcasts
      move(alia_pawn, 1, 7)

      expect(stream_messages(table_stream_of(party))).to be_empty
      expect(stream_messages(gm_stream_of(party))).to be_empty
    end
  end

  describe "section 5: outside her character's turn, a player does not move" do
    it "refuses a move of 1 cell during the turn of another participant (422), the pawn stays" do
      start_alia_and_brom
      next_turn_as_gm
      sign_in_through_form(scene[:alia_user])
      move(alia_pawn, 1, 2)

      expect(response).to have_http_status(:unprocessable_content)
      expect(cell_of(alia_pawn)).to eq(CombatHelpers::ALIA_CELL)
    end

    it "gives a fresh 6 cells at the start of her next turn" do
      start_alia_and_brom
      sign_in_through_form(scene[:alia_user])
      move(alia_pawn, 1, 7)
      2.times { next_turn_as_gm }

      expect(movement_seen_by_alia).to eq("used" => 0, "max" => 6, "remaining" => 6)
      move(alia_pawn, 1, 1)
      expect(response).to have_http_status(:success)
      expect(cell_of(alia_pawn)).to eq([ 1, 1 ])
    end
  end

  describe "section 5: the game master has no limit" do
    it "moves the pawn of a player by more than 6 cells, out of her turn" do
      start_alia_and_brom
      next_turn_as_gm
      alia_pawn.update_columns(x: 0, y: 0)
      move(alia_pawn, 5, 7)

      expect(response).to have_http_status(:success)
      expect(cell_of(alia_pawn)).to eq([ 5, 7 ])
    end
  end

  describe "section 5: outside combat nothing changes" do
    it "lets a player move more than 6 cells when no combat is active" do
      alia_pawn.update_columns(x: 1, y: 0)
      sign_in_through_form(scene[:alia_user])
      move(alia_pawn, 1, 7)

      expect(response).to have_http_status(:success)
      expect(cell_of(alia_pawn)).to eq([ 1, 7 ])
    end

    it "lets a player move again without limit once the combat is over" do
      start_alia_and_brom
      send_json(:delete, combat_path(party))
      alia_pawn.update_columns(x: 1, y: 0)
      sign_in_through_form(scene[:alia_user])
      move(alia_pawn, 1, 7)
      move(alia_pawn, 1, 0)

      expect(response).to have_http_status(:success)
      expect(cell_of(alia_pawn)).to eq([ 1, 0 ])
    end
  end

  describe "section 5: the « n / 6 cases » counter is computed by the server" do
    it "gives the game master the movement of every participant" do
      start_alia_and_brom
      sign_in_through_form(scene[:alia_user])
      move(alia_pawn, 1, 4)
      sign_in_through_form(scene[:gm])

      combat = read_combat(party)
      expect(participant_named(combat, "Alia")["movement"]).to eq("used" => 3, "max" => 6, "remaining" => 3)
      expect(participant_named(combat, "Brom")["movement"]).to eq("used" => 0, "max" => 6, "remaining" => 6)
    end

    it "ignores a forged counter sent with the move" do
      start_alia_and_brom
      sign_in_through_form(scene[:alia_user])
      send_json(:patch, "/parties/#{party.id}/token_positions/#{alia_pawn.id}", { x: 1, y: 4, movement_used: 0 })

      expect(movement_seen_by_alia).to eq("used" => 3, "max" => 6, "remaining" => 3)
    end
  end
end
