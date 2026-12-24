require "rails_helper"

# Acceptance (tactical combat): a player only uses the weapons his race and his
# job may equip, and shows his aim to the game master, who alone gets the real
# effect live. Contract: spec/support/combat_aim_helpers.rb.
RSpec.describe "Aim shown to the game master", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:bomb) { weapon(range: 8, range_type: "area", name: "Grenade", damage: "2d6") }
  let(:bow) { weapon(range: 5) }

  before do
    Rails.cache.clear
    fix_initiative_die
    far_sighted(scene[:alia])
  end

  after { Rails.cache.clear }

  def weapon(**attributes) = create(:armory, universe: party.universe, **attributes)

  # Alia's turn, her player online and signed in, nothing broadcast yet.
  def alia_turn(fighting: [ scene[:wolf_token], scene[:ghoul_token] ])
    go_online(party, scene[:alia_user])
    start_until_alia(scene, creature_tokens: fighting)
    sign_in_through_form(scene[:alia_user])
    clear_broadcasts
  end

  describe "what the game master and the player get" do
    it "sends the weapon, the aimed cell, the touched cells and every touched pawn to the game master" do
      alia_turn
      answer = accepted_aim(party, bomb, x: 2, y: 2)

      expect(events(gm_stream_of(party), "aim_shown").size).to eq(1)
      expect(last_aim(party)).to match(
        "participant_id" => participant_of(party, scene[:alia]).id,
        "weapon" => { "id" => bomb.id, "name" => "Grenade", "damage" => "2d6" },
        "cell" => [ 2, 2 ], "direction" => nil, "cells" => match_array(rectangle(1..3, 1..3)),
        "touched" => match_array(%i[alia brom wolf_token].map { |key| touched_entry(party, scene[key]) })
      )
      expect(answer).to eq(read_json(area_path(party, bomb, x: 2, y: 2)))
    end

    it "sends the direction of a line, without aimed cell" do
      alia_turn
      line = weapon(range: 1, range_type: "area", area_shape: "line", area_size: 3)
      accepted_aim(party, line, direction: "e")

      expect(last_aim(party)).to include("cell" => nil, "direction" => "e", "cells" => [ [ 2, 1 ], [ 3, 1 ], [ 4, 1 ] ],
                                         "touched" => [ touched_entry(party, scene[:wolf_token]) ])
    end

    it "touches the aimed cell only with a targeted weapon, an empty one included" do
      alia_turn
      answers = [ [ 3, 1 ], [ 4, 1 ] ].map { |x, y| accepted_aim(party, bow, x: x, y: y) }

      expect(answers).to eq([ { "cells" => [ [ 3, 1 ] ], "touched" => [ participant_of(party, scene[:wolf_token]).id ] },
                              { "cells" => [ [ 4, 1 ] ], "touched" => [] } ])
      expect(last_aim(party)).to include("cell" => [ 4, 1 ], "cells" => [ [ 4, 1 ] ], "touched" => [])
    end

    it "names a hidden creature to the game master, even out of the fight, and answers the player the same without it" do
      alia_turn(fighting: [ scene[:wolf_token] ])
      with_ghoul = accepted_aim(party, bomb, x: 9, y: 4)
      shown = last_aim(party)
      scene[:ghoul_token].update_columns(x: 11, y: 7)

      expect(shown["touched"]).to eq([ touched_entry(party, scene[:ghoul_token], fighting: false) ])
      expect(with_ghoul).to match("cells" => match_array(rectangle(8..10, 3..5)), "touched" => [])
      expect(accepted_aim(party, bomb, x: 9, y: 4)).to eq(with_ghoul)
      expect(last_aim(party)["touched"]).to eq([])
    end

    it "applies the unseen walls for the game master only, even under the aimed cell" do
      alia_turn
      before = accepted_aim(party, bomb, x: 9, y: 4)
      rewrite_cell(scene[:map], [ 9, 3 ], "wall")
      expect(accepted_aim(party, bomb, x: 9, y: 4)).to eq(before)
      expect(last_aim(party)["cells"]).not_to include([ 9, 3 ])

      rewrite_cell(scene[:map], [ 9, 4 ], "wall")
      expect(accepted_aim(party, bomb, x: 9, y: 4)).to eq(before)
      expect(last_aim(party)).to include("cells" => [], "touched" => [])
    end

    it "broadcasts on the stream of the game master and on no other one, the screen included" do
      usable_tv_link(party)
      alia_turn
      streams = []
      allow(ActionCable.server).to receive(:broadcast).and_wrap_original do |original, stream, *rest, **options|
        streams << stream
        original.call(stream, *rest, **options)
      end
      accepted_aim(party, bomb, x: 9, y: 4)

      expect(streams).to eq([ gm_stream_of(party) ])
      expect(all_messages(scene).size).to eq(1)
    end

    it "believes nothing of the request and stores nothing" do
      alia_turn
      stored = -> { [ participant_of(party, scene[:alia]).attributes, scene[:map].reload.attributes ] }
      before = stored.call
      accepted_aim(party, bomb, x: 2, y: 2, cells: [ [ 9, 4 ] ], touched: [ scene[:ghoul_token].id ], range: 50, damage: "9d9",
                                area_size: 3, direction: "e", participant_id: participant_of(party, scene[:brom]).id)

      expect(last_aim(party)).to include("participant_id" => participant_of(party, scene[:alia]).id, "direction" => nil,
                                         "cells" => match_array(rectangle(1..3, 1..3)))
      expect(last_aim(party).dig("weapon", "damage")).to eq("2d6")
      expect(stored.call).to eq(before)
    end
  end

  describe "refusals, never broadcast" do
    after { expect(all_messages(scene)).to be_empty }

    it "refuses an aim out of range, off the map, on a known wall, out of sight or missing (422)" do
      alia_turn
      short = weapon(range: 1, range_type: "area")
      long_bow = weapon(range: 9)
      statuses = [ [ short, { x: 3, y: 1 } ], [ bow, { x: 1, y: 7 } ], [ bow, { x: -1, y: 1 } ], [ bow, { x: 6, y: 1 } ],
                   [ long_bow, { x: 9, y: 4 } ], [ bow, {} ], [ bomb, { direction: "e" } ] ]
                 .map { |weapon, aim| show_aim(party, weapon, **aim).status }

      expect(statuses).to all(eq(422))
    end

    it "is refused (404) out of turn, to the game master, to a stranger and to the player of another party" do
      other_scene = combat_scene
      alia_turn
      statuses = [ scene[:brom_user], scene[:gm], create(:user), other_scene[:alia_user] ].map do |account|
        sign_in_through_form(account)
        show_aim(party, bomb, x: 2, y: 2).status
      end

      expect(statuses).to eq([ 404 ] * 4)
      expect(all_messages(other_scene)).to be_empty
    end

    it "is refused to a visitor and without CSRF token" do
      alia_turn
      show_aim(party, bomb, token: :none, x: 2, y: 2)
      expect(response).not_to have_http_status(:success)

      reset!
      send_json(:post, aim_path(party), { armory_id: bomb.id, x: 2, y: 2 }, token: session_csrf_token(signed_in: false))
      expect(response).to have_http_status(:unauthorized)
    end

    it "is refused (404) without combat and during the placement phase" do
      sign_in_through_form(scene[:alia_user])
      expect(show_aim(party, bomb, x: 2, y: 2)).to have_http_status(:not_found)

      start_combat_aside(party, scene[:gm], characters: [ scene[:alia] ], placement: true)
      clear_broadcasts
      expect(show_aim(party, bomb, x: 2, y: 2)).to have_http_status(:not_found)
    end

    it "refuses a weapon of another universe (404) and an armor (4xx)" do
      alia_turn

      expect(show_aim(party, create(:armory, :area), x: 2, y: 2)).to have_http_status(:not_found)
      expect(show_aim(party, create(:armor, universe: party.universe), x: 2, y: 2).status).to be_between(400, 499)
    end
  end

  describe "weapons the race and the job may equip" do
    let!(:forbidden) do
      weapon(name: "Interdite", range: 5, range_type: "area", all_races: false, all_jobs: false,
             allowed_races: [ scene[:brom].race ], allowed_jobs: [ scene[:brom].job ])
    end
    let!(:by_job) do
      weapon(name: "Par le métier", range: 4, all_races: false, all_jobs: false,
             allowed_races: [ scene[:brom].race ], allowed_jobs: [ scene[:alia].job ])
    end

    it "lists them alone to the player, every weapon to the game master, never an armor nor another universe" do
      create(:armor, universe: party.universe)
      create(:armory)
      alia_turn
      mine = read_json(weapons_path(party))["weapons"]
      sign_in_through_form(scene[:gm])

      expect(mine.map { |entry| entry["id"] }).to eq([ by_job.id ])
      expect(mine.first).to eq(by_job.reload.attributes.slice(*CombatAimHelpers::WEAPON_KEYS))
      expect(read_json(weapons_path(party))["weapons"].map { |entry| entry["id"] }).to eq([ forbidden.id, by_job.id ])
    end

    it "refuses the player any other one like an unknown weapon (404), without broadcast; the game master has no such limit" do
      alia_turn
      reads = [ targeting_path(party, forbidden), area_path(party, forbidden, x: 2, y: 2) ]
      statuses = reads.map { |path| send_json(:get, path).status } << show_aim(party, forbidden, x: 2, y: 2).status

      expect(statuses).to eq([ 404 ] * 3)
      expect(all_messages(scene)).to be_empty
      expect(accepted_aim(party, by_job, x: 3, y: 1)["cells"]).to eq([ [ 3, 1 ] ])
      sign_in_through_form(scene[:gm])
      reads.each { |path| read_json(path) }
    end
  end

  it "accepts 20 aims a minute per account, then answers 429 without broadcast, and does not limit another account" do
    alia_turn
    CombatAimHelpers::AIM_LIMIT.times { accepted_aim(party, bomb, x: 2, y: 2) }
    clear_broadcasts
    show_aim(party, bomb, x: 2, y: 2)

    expect(response).to have_http_status(:too_many_requests)
    expect(response.parsed_body["errors"]).to be_present
    expect(all_messages(scene)).to be_empty

    sign_in_through_form(scene[:gm])
    send_json(:post, combat_path(party, "/next_turn"))
    sign_in_through_form(scene[:brom_user])
    accepted_aim(party, bomb, x: 2, y: 2)
  end

  describe "GET /parties/:party_id/combat/weapons, with the isolation matrix" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_format) { :json }
      let(:request_verb) { :get }
      let(:path_for_party) do
        lambda do |target|
          own = target == party
          solo_combat(target, own ? player : other_table_player, own ? game_master : other_table_game_master)
          weapons_path(target)
        end
      end
    end
  end
end
