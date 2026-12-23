require "rails_helper"

# Acceptance (combat, server side), section 2: current hit points stay between
# 0 and the maximum, and the state is computed by the server (docs/combat.md,
# "États de PV": Wounded at 50 % of the maximum or less, Critical at 25 % or
# less, Down at 0). Contract: spec/support/combat_helpers.rb.
RSpec.describe "Rules::HitPoints" do
  # Resolved inside the examples, so that a missing module fails the examples
  # instead of stopping the whole suite at load time.
  def described_module = Rules::HitPoints

  describe "section 2: hit points stay bounded between 0 and the maximum" do
    it "subtracts damage" do
      expect(described_module.apply(current: 20, max: 20, delta: -7)).to eq(13)
    end

    it "never goes below 0, whatever the damage" do
      expect(described_module.apply(current: 3, max: 20, delta: -50)).to eq(0)
    end

    it "adds healing" do
      expect(described_module.apply(current: 5, max: 20, delta: 4)).to eq(9)
    end

    it "never goes above the maximum, whatever the healing" do
      expect(described_module.apply(current: 18, max: 20, delta: 50)).to eq(20)
    end

    it "brings a down character back from 0 by healing" do
      expect(described_module.apply(current: 0, max: 20, delta: 1)).to eq(1)
    end
  end

  describe "section 2: the state (Wounded, Critical, Down) is computed by the server" do
    {
      [ 20, 20 ] => nil,
      [ 11, 20 ] => nil,
      [ 10, 20 ] => "wounded",
      [ 6, 20 ] => "wounded",
      [ 5, 20 ] => "critical",
      [ 1, 20 ] => "critical",
      [ 0, 20 ] => "down",
      # Odd maximum: 50 % of 7 is 3.5, 25 % is 1.75.
      [ 4, 7 ] => nil,
      [ 3, 7 ] => "wounded",
      [ 2, 7 ] => "wounded",
      [ 1, 7 ] => "critical"
    }.each do |(current, max), state|
      it "gives #{state.inspect} for #{current} / #{max} hit points" do
        expect(described_module.state(current: current, max: max)).to eq(state)
      end
    end
  end
end
