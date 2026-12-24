require "rails_helper"

# Acceptance (tactical combat), "Phase de placement": between the launch and the
# first turn, each player may change his start cell and the game master places
# everybody, then closes the phase. Contract:
# spec/support/tactical_combat_helpers.rb.
RSpec.describe "Placement phase", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:alia_pawn) { scene[:alia].token_position }

  before do
    fix_initiative_die
    draw_scene(scene, "A.....#.....", "...W..#.....", "..B...#.....", "......#.....",
               "......#..G..", "......#.....", "......#.....", "......#.....")
    far_sighted(scene[:alia])
    go_online(party, scene[:alia_user])
    sign_in_through_form(scene[:gm])
  end

  def launch(placement: true, characters: [ scene[:alia], scene[:brom] ])
    send_json(:post, combat_path(party), { character_ids: characters.map(&:id),
                                           creature_token_ids: [ scene[:wolf_token].id ], placement: placement })
    response.parsed_body["combat"]
  end

  def move_alia(cell) = move_pawn(party, alia_pawn, cell)

  describe "launch" do
    it "opens the phase when asked: nobody is current, for the game master and for the table" do
      combat = launch

      expect(response).to have_http_status(:created)
      expect(combat["phase"]).to eq("placement")
      expect([ current_name(combat), participants_of(combat).size ]).to eq([ nil, 3 ])
      table = events(table_stream_of(party), "combat_updated").last["combat"]
      expect([ table["phase"], current_name(table) ]).to eq([ "placement", nil ])
      expect(table.keys - CombatHelpers::TABLE_COMBAT_KEYS).to be_empty
    end

    it "starts at the first turn without the phase" do
      combat = launch(placement: false)

      expect([ combat["phase"], combat["round"] ]).to eq([ "turns", 1 ])
      expect(current_name(combat)).to start_with("Loup des brumes")
    end

    it "refuses any other value (422) and starts nothing" do
      launch(placement: "maybe")

      expect(response).to have_http_status(:unprocessable_content)
      expect(active_combats(party)).to be_empty
    end
  end

  describe "a player during the phase" do
    before do
      launch
      sign_in_through_form(scene[:alia_user])
    end

    it "moves within 6 cells of the start cell, not of the last one, and no movement is counted" do
      statuses = [ [ 0, 6 ], [ 0, 7 ], [ 5, 6 ], [ 0, 0 ] ].map { |cell| move_alia(cell).status }

      expect(statuses).to eq([ 200, 422, 200, 200 ])
      expect(read_combat(party).dig("me", "movement")).to eq("used" => 0, "max" => 6, "remaining" => 6)
    end

    it "gets the cells where he may stand, computed from the start cell" do
      move_alia([ 0, 6 ])

      expect(read_json(reachable_cells_path(party))["cells"])
        .to match_array(rectangle(0..5, 0..6) - [ [ 0, 6 ], [ 2, 2 ], [ 3, 1 ] ])
    end

    it "gets the refusal of any impossible move for a wall, an occupied, an unseen or a too far cell" do
      answers = [ [ 6, 0 ], [ 2, 2 ], [ 3, 1 ], [ 9, 4 ], [ 8, 0 ], [ 0, 7 ] ].map { |cell| move_alia(cell).parsed_body }

      expect(answers).to all(eq(impossible_move))
      expect(cell_of(alia_pawn)).to eq([ 0, 0 ])
    end

    it "takes no turn, action nor aim" do
      weapon = create(:armory, universe: party.universe, range: 5)
      participant = participant_of(party, scene[:alia])
      send_json(:patch, participants_path(party, participant.id), { action_used: true })
      expect(response.status).to be_between(400, 499)
      expect(participant.reload.action_used).to be(false)

      send_json(:get, targeting_path(party, weapon))
      expect(response).to have_http_status(:not_found)
    end
  end

  it "gives a hidden creature away neither by the cells offered nor by the refusal" do
    ChannelPresence.where(party_id: party.id).delete_all
    launch
    sign_in_through_form(scene[:alia_user])

    expect(read_json(reachable_cells_path(party))["cells"]).to include([ 3, 1 ])
    move_alia([ 3, 1 ])
    expect([ response.status, response.parsed_body ]).to eq([ 422, impossible_move ])
  end

  it "does not let a player who takes no part in the combat move" do
    launch(characters: [ scene[:brom] ])
    sign_in_through_form(scene[:alia_user])
    move_alia([ 0, 1 ])

    expect(response).to have_http_status(:unprocessable_content)
    expect(cell_of(alia_pawn)).to eq([ 0, 0 ])
  end

  describe "the game master during the phase" do
    before { launch }

    it "places pawns and creatures anywhere; the cell he chose for a player is the new start cell" do
      statuses = [ move_alia([ 5, 7 ]).status,
                   send_json(:patch, creature_tokens_path(party, scene[:wolf_token].id), { x: 11, y: 7 }).status ]
      expect(statuses).to all(be_between(200, 299))
      expect(cell_of(scene[:wolf_token])).to eq([ 11, 7 ])

      sign_in_through_form(scene[:alia_user])
      expect(move_alia([ 0, 7 ]).status).to eq(200)
      expect(move_alia([ 0, 0 ]).status).to eq(422)
    end

    it "cannot pass a turn nor open the turns by adding a participant" do
      send_json(:post, combat_path(party, "/next_turn"))
      expect(response.status).to be_between(400, 499)

      send_json(:post, participants_path(party), { creature_token_id: scene[:ghoul_token].id })
      combat = read_combat(party)
      expect([ combat["phase"], combat["round"], current_name(combat) ]).to eq([ "placement", 1, nil ])
    end

    it "closes the phase: first turn of round 1, no movement counted, everybody told" do
      move_alia([ 5, 7 ])
      clear_broadcasts
      send_json(:delete, placement_path(party))

      expect(response).to have_http_status(:success)
      combat = read_combat(party)
      expect([ combat["phase"], combat["round"] ]).to eq([ "turns", 1 ])
      expect(current_name(combat)).to start_with("Loup des brumes")
      expect(participants_of(combat).map { |entry| entry.dig("movement", "used") }).to all(eq(0))
      expect(events(table_stream_of(party), "combat_updated").last.dig("combat", "phase")).to eq("turns")
    end

    it "cannot close it twice (4xx), the turn stays" do
      send_json(:delete, placement_path(party))
      send_json(:post, combat_path(party, "/next_turn"))
      send_json(:delete, placement_path(party))

      expect(response.status).to be_between(400, 499)
      expect(current_name(read_combat(party))).to eq("Alia")
    end
  end
end

# Apart from the examples above, whose setup signs the game master in.
RSpec.describe "DELETE /parties/:party_id/combat/placement, isolation", :combat, type: :request do
  it_behaves_like "une ressource cloisonnée à la partie" do
    let(:request_format) { :json }
    let(:request_verb) { :delete }
    let(:allowed_roles) { :gm_only }
    let(:unchanged_data) { -> { Combat.order(:id).pluck(:current_participant_id) } }
    let(:path_for_party) do
      lambda do |target|
        own = target == party
        solo_combat(target, own ? player : other_table_player, own ? game_master : other_table_game_master, placement: true)
        placement_path(target)
      end
    end
  end
end
