require "rails_helper"

# The header of the screen tells the mode of the table: "combat" while a
# combat is active, "exploration" otherwise.
RSpec.describe TvProjection, ".initial_state mode", :combat do
  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  it "is exploration without combat, combat while one is active, exploration again once ended" do
    expect(described_class.initial_state(party)[:party][:mode]).to eq("exploration")

    combat = CombatEncounter.start(party, [ scene[:alia] ])
    expect(described_class.initial_state(party)[:party][:mode]).to eq("combat")

    CombatEncounter.new(combat).finish
    expect(described_class.initial_state(party)[:party][:mode]).to eq("exploration")
  end
end
