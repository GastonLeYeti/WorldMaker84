require "rails_helper"

# Fog of war during the placement phase: a character fighting sees from its
# start cell, so that trying cells explores nothing (docs/combat.md, « Phase de
# placement »). Alia discovers the ghoul from CORNER, never from her start cell.
RSpec.describe "Vision during the placement phase", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:map) { scene[:map].reload }
  let(:corner) { [ 2, 3 ] }
  let(:ghoul_cell) { [ 5, 0 ] }

  before do
    fix_initiative_die
    draw_scene(scene, "A.#..G......", "..#.........", "............", "............",
               "............", "............", "............", "B..........W")
    far_sighted(scene[:alia])
    go_online(party, scene[:alia_user])
    PartyVision.recompute_party(party.id)
    sign_in_through_form(scene[:gm])
    send_json(:post, combat_path(party), { character_ids: [ scene[:alia].id, scene[:brom].id ],
                                           creature_token_ids: [ scene[:ghoul_token].id ], placement: true })
  end

  def move_alia(cell, as: :alia_user)
    sign_in_through_form(scene[as])
    move_pawn(party, scene[:alia].token_position, cell)
    expect(response).to have_http_status(:ok)
  end

  def cells_offered_to_alia
    sign_in_through_form(scene[:alia_user])
    read_json(reachable_cells_path(party))["cells"]
  end

  def visible = PartyVision.visible_cells(map)

  # As the game master.
  def delete_as_gm(path)
    sign_in_through_form(scene[:gm])
    clear_broadcasts
    send_json(:delete, path)
    expect(response).to have_http_status(:success)
  end

  def last_fog = events(table_stream_of(party), "fog_updated").last

  it "neither shows nor remembers anything new when a player tries cells" do
    before = [ visible, map.seen_cells ]
    cells = cells_offered_to_alia
    clear_broadcasts
    move_alia(corner)

    expect([ visible, map.reload.seen_cells ]).to eq(before)
    expect(visible).not_to include(ghoul_cell)
    expect(PartyVision.pawn_view(map, scene[:alia].token_position.reload)).not_to include(ghoul_cell)
    expect(last_fog["creature_tokens"].to_s).not_to include("Goule")
    expect(read_json(reachable_cells_path(party))["cells"]).to match_array(cells - [ corner ] + [ [ 0, 0 ] ])
  end

  it "stays so when the vision is recomputed for another reason" do
    move_alia(corner)
    PartyVision.recompute_party(party.id)

    expect(PartyVision.fog_matrix(map, visible)[0][5]).to eq("unseen")
  end

  it "shows what is seen from the chosen cell once the phase is closed" do
    move_alia(corner)
    delete_as_gm(placement_path(party))

    expect(visible).to include(ghoul_cell)
    expect(last_fog.dig("map", "fog")[0][5]).to eq("visible")
    expect(Fog::SeenBitmap.seen?(map.reload.seen_cells, width: map.width, x: 5, y: 0)).to be(true)
  end

  it "does so too when the combat ends during the phase" do
    move_alia(corner)
    delete_as_gm(combat_path(party))

    expect(last_fog.dig("map", "fog")[0][5]).to eq("visible")
  end

  it "does so too for a participant removed during the phase" do
    move_alia(corner)
    delete_as_gm(participants_path(party, participant_of(party, scene[:alia]).id))

    expect(last_fog.dig("map", "fog")[0][5]).to eq("visible")
  end

  it "follows the game master, whose cell is the new start cell" do
    move_alia(corner, as: :gm)
    expect(visible).to include(ghoul_cell)

    move_alia([ 0, 3 ])
    expect(visible).to include(ghoul_cell)
  end

  it "sees nothing from a start cell cut off by a resize" do
    participant_of(party, scene[:alia]).update!(start_x: 40, start_y: 0)

    expect(visible).to be_empty
  end
end
