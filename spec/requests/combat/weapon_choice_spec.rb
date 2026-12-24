require "rails_helper"

# Weapon choice, on top of the acceptance specs (aim_spec.rb): a weapon a
# player may not use is told apart from an unknown one by nothing, a member
# without sheet has no weapon, and an unpublished map serves nothing.
RSpec.describe "Weapon choice", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:universe) { party.universe }
  let!(:free) { create(:armory, universe: universe, name: "Arc", range: 5) }

  before do
    fix_initiative_die
    start_until_alia(scene)
  end

  it "answers a player for a reserved weapon exactly as for an unknown one" do
    reserved = create(:armory, :area, universe: universe, range: 5, all_jobs: false, allowed_jobs: [ create(:job, universe: universe) ])
    sign_in_through_form(scene[:alia_user])
    ids = [ reserved.id, create(:armory).id, create(:armor, universe: universe).id, 0, "abc" ]
    answers = ids.flat_map do |id|
      [ "/targeting?armory_id=#{id}", "/area?armory_id=#{id}&x=2&y=2" ].map do |suffix|
        send_json(:get, combat_path(party, suffix))
        [ response.status, response.body ]
      end
    end

    expect(answers.uniq).to eq([ [ 404, { error: "not_found" }.to_json ] ])
  end

  it "offers nothing to a player without sheet" do
    sign_in_through_form(player_of(party))

    expect(read_json(weapons_path(party))["weapons"]).to eq([])
  end

  it "serves no cell nor aim to a player on an unpublished map" do
    sign_in_through_form(scene[:alia_user])
    party.map_state.update_columns(published_at: nil)
    statuses = [ reachable_cells_path(party), targeting_path(party, free) ].map { |path| send_json(:get, path).status }

    expect(statuses << show_aim(party, free, x: 2, y: 2).status).to all(eq(404))
  end
end
