require "rails_helper"

# Acceptance (tactical combat), "Portée et cibles" and "Formes de zone": range,
# targets and touched cells computed by the server from the weapon; what a
# player gets never betrays a hidden creature nor an unseen wall; an area
# thrown blindly leaves the fog as it is. The game master sees everything.
# Contract: spec/support/tactical_combat_helpers.rb.
RSpec.describe "Weapon targeting", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:creatures) { [ scene[:wolf_token], scene[:ghoul_token] ].select { |token| CreatureToken.exists?(token.id) } }

  before { fix_initiative_die }

  def weapon(range:, **attributes) = create(:armory, universe: party.universe, range: range, **attributes)

  def area_weapon(shape, size, range: 5) = weapon(range: range, range_type: "area", area_shape: shape, area_size: size)

  def ids(*fighters) = fighters.map { |fighter| participant_of(party, fighter).id }

  # Alia's turn, every creature of the map fighting, her player signed in.
  def alia_turn(online: %i[alia_user])
    online.each { |key| go_online(party, scene[key]) }
    start_until_alia(scene, creature_tokens: creatures)
    sign_in_through_form(scene[:alia_user])
  end

  def as_game_master(path)
    sign_in_through_form(scene[:gm])
    read_json(path)
  end

  describe "range and targets of a weapon" do
    before do
      draw_scene(scene, "......#.....", ".A....#.....", "..B...#.....", "......#.....", "....W.#..G..", "......#.....")
      far_sighted(scene[:alia])
      alia_turn
    end

    it "counts a diagonal for one cell and gives the other participants within range and sight" do
      answer = read_json(targeting_path(party, weapon(range: 3)))

      expect(answer.keys).to contain_exactly("range", "cells", "targets")
      expect(answer["range"]).to eq(3)
      expect(answer["cells"]).to match_array(rectangle(0..4, 0..4))
      expect(answer["targets"]).to match_array(ids(scene[:brom], scene[:wolf_token]))
    end

    it "leaves out a participant one cell too far, whatever range the request claims" do
      expect(read_json(targeting_path(party, weapon(range: 2), range: 9))["targets"]).to eq(ids(scene[:brom]))
    end

    it "gives a melee weapon without range one cell, a line its own size" do
      melee = weapon(range: nil, kind: "melee", range_type: nil)

      expect(read_json(targeting_path(party, melee))).to include("range" => 1, "cells" => match_array(rectangle(0..2, 0..2)))
      expect(read_json(targeting_path(party, area_weapon("line", 3, range: 9)))["range"]).to eq(3)
    end

    it "refuses a weapon of another universe (404) and an armor (4xx)" do
      send_json(:get, targeting_path(party, create(:armory)))
      expect(response).to have_http_status(:not_found)

      send_json(:get, targeting_path(party, create(:armor, universe: party.universe)))
      expect(response.status).to be_between(400, 499)
    end

    it "is refused to a player out of his turn (404), for the area as well" do
      sign_in_through_form(scene[:brom_user])
      statuses = [ targeting_path(party, weapon(range: 3)), area_path(party, area_weapon("circle", 1), x: 2, y: 2) ]
                 .map { |path| send_json(:get, path).status }

      expect(statuses).to eq([ 404, 404 ])
    end

    it "gives a player the cells within range beyond the wall, the known wall excluded and an unseen one never told" do
      bow = weapon(range: 8)
      before = read_json(targeting_path(party, bow))
      rewrite_cell(scene[:map], [ 8, 1 ], "wall")

      expect(before["cells"]).to include([ 8, 1 ], [ 9, 4 ])
      expect(before["cells"]).not_to include([ 6, 1 ])
      expect(read_json(targeting_path(party, bow))).to eq(before)
      expect(as_game_master(targeting_path(party, bow))["cells"]).not_to include([ 8, 1 ])
    end

    it "never tells a player the ghoul beyond the wall, even by an area weapon that reaches it" do
      bomb = area_weapon("circle", 1, range: 8)

      expect(read_json(targeting_path(party, bomb))["targets"]).to match_array(ids(scene[:brom], scene[:wolf_token]))
      expect(as_game_master(targeting_path(party, bomb))["targets"])
        .to match_array(ids(scene[:brom], scene[:wolf_token], scene[:ghoul_token]))
    end
  end

  describe "line of sight" do
    # Brom sees the wolf, so the table shows it; a wall hides it from Alia.
    before do
      draw_scene(scene, ".......", "A..#..W", ".......", "......B")
      [ scene[:alia], scene[:brom] ].each { |character| far_sighted(character) }
      alia_turn(online: %i[alia_user brom_user])
    end

    it "is needed by a targeted weapon, for the player and for the game master" do
      bow = weapon(range: 6)

      expect(read_json(targeting_path(party, bow))["targets"]).to eq(ids(scene[:brom]))
      expect(as_game_master(targeting_path(party, bow))["targets"]).to eq(ids(scene[:brom]))
    end

    it "is not needed by an area weapon: a cell within range is enough" do
      bomb = area_weapon("circle", 1, range: 6)

      expect(read_json(targeting_path(party, bomb))["targets"]).to match_array(ids(scene[:brom], scene[:wolf_token]))
      expect(read_json(area_path(party, bomb, x: 6, y: 1))["touched"]).to eq(ids(scene[:wolf_token]))
    end
  end

  # Alia fights without the party page open: the table does not show the wolf
  # her own pawn could see.
  describe "a creature the table does not show" do
    before do
      draw_scene(scene, "......", ".A....", "..B...", "......", "....W.", "......")
      far_sighted(scene[:alia])
      short_sighted(scene[:brom])
      alia_turn(online: %i[brom_user])
    end

    it "is neither a target nor a touched participant for the player, and leaves the answers unchanged" do
      paths = [ targeting_path(party, weapon(range: 4)), targeting_path(party, area_weapon("circle", 1)),
                area_path(party, area_weapon("circle", 1), x: 4, y: 4) ]
      present = paths.map { |path| read_json(path) }
      scene[:wolf_token].update_columns(x: 5, y: 0)

      expect(present.first["targets"]).to eq(ids(scene[:brom]))
      expect(present.last["touched"]).to eq([])
      expect(paths.map { |path| read_json(path) }).to eq(present)
    end

    it "is told to the game master" do
      expect(as_game_master(targeting_path(party, weapon(range: 4)))["targets"]).to include(*ids(scene[:wolf_token]))
      expect(read_json(area_path(party, area_weapon("circle", 1), x: 4, y: 4))["touched"]).to eq(ids(scene[:wolf_token]))
    end
  end

  describe "cells touched by an area" do
    before do
      far_sighted(scene[:alia])
      alia_turn
    end

    it "touches allies and the attacker, with the shape and the size of the weapon, never those of the request" do
      answer = read_json(area_path(party, area_weapon("circle", 1), x: 2, y: 2, area_shape: "cell", area_size: 0, size: 3))

      expect(answer.keys).to contain_exactly("cells", "touched")
      expect(answer["cells"]).to match_array(rectangle(1..3, 1..3))
      expect(answer["touched"]).to match_array(ids(scene[:alia], scene[:brom], scene[:wolf_token]))
    end

    it "starts a line from the attacker and stops it at the wall" do
      answer = read_json(area_path(party, area_weapon("line", 7, range: 1), direction: "e"))

      expect(answer).to eq("cells" => (2..5).map { |x| [ x, 1 ] }, "touched" => ids(scene[:wolf_token]))
    end

    { "out of range" => { x: 1, y: 7 }, "off the map" => { x: 1, y: 8 }, "negative" => { x: -1, y: 1 },
      "a known wall" => { x: 6, y: 1 }, "missing" => {}, "not a number" => { x: "a", y: 1 } }.each do |label, aim|
      it "refuses an aim #{label} (422)" do
        send_json(:get, area_path(party, area_weapon("circle", 1), **aim))

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "refuses an unknown or missing direction and a weapon without area (422)" do
      cone = area_weapon("cone", 2)
      statuses = [ area_path(party, cone, direction: "up"), area_path(party, cone), area_path(party, weapon(range: 5), x: 2, y: 2) ]
                 .map { |path| send_json(:get, path).status }

      expect(statuses).to all(eq(422))
    end
  end

  # The ghoul stands on [9, 4], beyond the wall, where nobody ever saw.
  describe "an area thrown blindly" do
    let(:blind) { area_path(party, area_weapon("circle", 1, range: 8), x: 9, y: 4) }

    before do
      far_sighted(scene[:alia])
      alia_turn
    end

    it "gives the player the whole shape and nobody, whatever the unseen cells hold" do
      expected = { "cells" => match_array(rectangle(8..10, 3..5)), "touched" => [] }

      expect(read_json(blind)).to match(expected)
      rewrite_cell(scene[:map], [ 9, 3 ], "wall")
      expect(read_json(blind)).to match(expected)
      rewrite_cell(scene[:map], [ 9, 4 ], "wall")
      expect(read_json(blind)).to match(expected)
    end

    it "gives the game master the real effect: the wall and the ghoul" do
      rewrite_cell(scene[:map], [ 9, 3 ], "wall")
      answer = as_game_master(blind)

      expect(answer["cells"]).to include([ 9, 4 ], [ 9, 5 ])
      expect(answer["cells"]).not_to include([ 9, 3 ])
      expect(answer["touched"]).to eq(ids(scene[:ghoul_token]))
    end

    it "leaves the fog as it is and broadcasts nothing" do
      seen = scene[:map].reload.seen_cells
      fog = TableProjection.map_state(scene[:map])
      clear_broadcasts
      read_json(blind)
      as_game_master(blind)

      expect(scene[:map].reload.seen_cells).to eq(seen)
      expect(TableProjection.map_state(scene[:map])).to eq(fog)
      expect(all_messages(scene)).to be_empty
    end
  end

  # An unseen wall on a line that starts from the attacker.
  it "does not shorten the line of a player at a wall he never saw" do
    draw_scene(scene, "##########", "#A....B..#", "##########")
    short_sighted(scene[:alia])
    alia_turn
    line = area_path(party, area_weapon("line", 3), direction: "e")
    before = read_json(line)
    rewrite_cell(scene[:map], [ 3, 1 ], "wall")

    expect(before["cells"]).to eq([ [ 2, 1 ], [ 3, 1 ], [ 4, 1 ] ])
    expect(read_json(line)).to eq(before)
    expect(as_game_master(line)["cells"]).to eq([ [ 2, 1 ] ])
  end

  context "with the isolation matrix" do
    def ready_combat(target)
      own = target == party
      solo_combat(target, own ? player : other_table_player, own ? game_master : other_table_game_master)
    end

    def weapon_of(target) = create(:armory, :area, universe: target.universe, range: 5)

    describe "GET /parties/:party_id/combat/targeting" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :get }
        let(:path_for_party) { ->(target) { ready_combat(target) && targeting_path(target, weapon_of(target)) } }
        let(:other_party_resource_path) do
          ->(target, foreign) { ready_combat(target) && targeting_path(target, weapon_of(foreign)) }
        end
      end
    end

    describe "GET /parties/:party_id/combat/area" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :get }
        let(:path_for_party) { ->(target) { ready_combat(target) && area_path(target, weapon_of(target), x: 2, y: 2) } }
        let(:other_party_resource_path) do
          ->(target, foreign) { ready_combat(target) && area_path(target, weapon_of(foreign), x: 2, y: 2) }
        end
      end
    end
  end
end
