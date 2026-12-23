require "rails_helper"

# The game master projection names the fighter of each participant
# (character_id or creature_token_id), so that damage and healing reach the
# right record; the table projection never carries them.
RSpec.describe "Fighter of each combat participant", :combat, type: :request do
  include AccountsHelpers

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  it "is given to the game master only" do
    sign_in_through_form(scene[:gm])
    fix_initiative_die
    start_combat(party, characters: [ scene[:alia] ], creature_tokens: [ scene[:wolf_token] ])

    gm = read_combat(party)["participants"]
    expect(gm.map { |entry| [ entry["character_id"], entry["creature_token_id"] ] })
      .to contain_exactly([ scene[:alia].id, nil ], [ nil, scene[:wolf_token].id ])

    sign_in_through_form(scene[:alia_user])
    table = read_combat(party)["participants"]
    expect(table.flat_map(&:keys).uniq).to contain_exactly("id", "name", "kind", "current")
  end
end
