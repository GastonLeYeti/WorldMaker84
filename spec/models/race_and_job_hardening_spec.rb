require "rails_helper"

# Developer specs beyond the acceptance ones: modifiers out of the integer
# column range are validation errors, and a universe holding races or jobs
# cannot be destroyed.
RSpec.describe "Race and Job hardening", type: :model do
  let(:universe) { create(:universe) }

  { Race => :race, Job => :job }.each do |model, factory|
    describe model.name do
      it "refuses a modifier beyond the integer column range with a validation error, not a RangeError" do
        record = build(factory, universe: universe, strength_modifier: 10**10)

        expect { expect(record.save).to be(false) }.not_to change(model, :count)
        expect(record.errors[:strength_modifier]).to be_present
      end

      it "accepts the bounds of the integer column range" do
        record = build(factory, universe: universe, strength_modifier: -(2**31), charisma_modifier: (2**31) - 1)

        expect(record.save).to be(true)
      end

      it "keeps its universe from being destroyed, with a validation error" do
        create(factory, universe: universe)

        expect(universe.destroy).to be(false)
        expect(universe.errors[:base]).to be_present
        expect(Universe.exists?(universe.id)).to be(true)
      end
    end
  end
end
