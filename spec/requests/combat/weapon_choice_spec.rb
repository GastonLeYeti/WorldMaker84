require "rails_helper"

# Weapons offered to the current participant (docs/combat.md, « Choix de
# l'arme »): those the race and the job of the character may equip for a player,
# every weapon of the universe of the party for the game master.
RSpec.describe "Weapon choice", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:universe) { party.universe }
  let!(:free) { create(:armory, universe: universe, name: "Arc", range: 5) }
  let!(:own) { restricted("Bâton", scene[:alia].job) }
  let!(:reserved) { restricted("Hache", create(:job, universe: universe)) }
  let!(:armor) { create(:armor, universe: universe, name: "Cotte") }
  let!(:foreign) { create(:armory, name: "Lance") }

  before { fix_initiative_die }

  def restricted(name, job)
    create(:armory, :area, universe: universe, name: name, range: 5, all_jobs: false, allowed_jobs: [ job ])
  end

  def weapons_path = combat_path(party, "/weapons")

  def alia_turn
    start_until_alia(scene)
    sign_in_through_form(scene[:alia_user])
  end

  def names(path) = read_json(path)["weapons"].pluck("name")

  it "offers a player the weapons his character may equip, with what is needed to aim only" do
    alia_turn
    weapons = read_json(weapons_path)["weapons"]

    expect(weapons.pluck("name")).to eq(%w[Arc Bâton])
    expect(weapons.last).to eq("id" => own.id, "name" => "Bâton", "kind" => own.kind, "damage" => own.damage,
                               "range" => 5, "range_type" => "area", "area_shape" => "circle", "area_size" => 1)
  end

  it "offers the game master every weapon of the universe of the party, and nothing else" do
    start_until_alia(scene)

    expect(names(weapons_path)).to eq(%w[Arc Bâton Hache])
  end

  it "answers a player for a reserved weapon exactly as for an unknown one, the game master may use it" do
    alia_turn
    answers = [ reserved.id, foreign.id, armor.id, 0, "abc" ].flat_map do |id|
      [ "/targeting?armory_id=#{id}", "/area?armory_id=#{id}&x=2&y=2" ].map do |suffix|
        send_json(:get, combat_path(party, suffix))
        [ response.status, response.body ]
      end
    end
    expect(answers.uniq).to eq([ [ 404, { error: "not_found" }.to_json ] ])

    sign_in_through_form(scene[:gm])
    expect(read_json(targeting_path(party, reserved))["range"]).to eq(5)
  end

  it "answers 404 to a player out of his turn, during the placement phase and on an unpublished map" do
    alia_turn
    party.map_state.update_columns(published_at: nil)
    paths = [ weapons_path, reachable_cells_path(party), targeting_path(party, free) ]
    expect(paths.map { |path| send_json(:get, path).status }).to all(eq(404))

    party.map_state.update_columns(published_at: Time.current)
    Combat.active_for(party).update_columns(placement: true, current_participant_id: nil)
    expect(send_json(:get, weapons_path).status).to eq(404)

    Combat.active_for(party).update_columns(placement: false, current_participant_id: participant_of(party, scene[:brom]).id)
    expect(send_json(:get, weapons_path).status).to eq(404)
  end
end

# Apart from the examples above, whose universe is not the one of the matrix.
RSpec.describe "GET /parties/:party_id/combat/weapons, isolation", :combat, type: :request do
  include AccountsHelpers

  it_behaves_like "une ressource cloisonnée à la partie" do
    let(:request_format) { :json }
    let(:request_verb) { :get }
    let(:path_for_party) do
      lambda do |target|
        own_party = target == party
        solo_combat(target, own_party ? player : other_table_player, own_party ? game_master : other_table_game_master)
        combat_path(target, "/weapons")
      end
    end
  end
end
