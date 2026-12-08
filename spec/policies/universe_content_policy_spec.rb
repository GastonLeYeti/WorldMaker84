require "rails_helper"

# Hardening of RacePolicy / JobPolicy beyond the acceptance specs: rights are
# computed from the stored universe and from the universe object assigned in
# memory (re-read from the database, an unsaved one counting as missing), so a
# record cannot be moved into or out of a universe the user does not own.
RSpec.describe UniverseContentPolicy, type: :model do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:own_universe) { create(:universe, owner: owner) }
  let(:second_own_universe) { create(:universe, owner: owner) }
  let(:foreign_universe) { create(:universe, owner: other) }
  let(:official) { create(:universe, :official) }

  def all_rights(policy) = %i[show? create? update? destroy?].map { |right| policy.public_send(right) }

  { RacePolicy => :race, JobPolicy => :job }.each do |policy_class, factory|
    describe policy_class.name do
      let(:record) { create(factory, universe: own_universe) }

      it "lets the owner move his record between two of his own universes" do
        record.universe = second_own_universe

        expect(policy_class.new(owner, record).update?).to be(true)
      end

      it "denies the owner moving his record into a foreign universe" do
        record.universe = foreign_universe

        expect(policy_class.new(owner, record).update?).to be(false)
      end

      it "denies the owner moving his record into an official universe" do
        record.universe = official

        expect(policy_class.new(owner, record).update?).to be(false)
      end

      it "denies a foreign game master pulling a record into his own universe" do
        record.universe = foreign_universe

        expect(policy_class.new(other, record).update?).to be(false)
      end

      it "denies the owner moving his record into an unsaved universe of another game master" do
        record.universe = Universe.new(name: "Built in memory", owner: other)

        expect(policy_class.new(owner, record).update?).to be(false)
      end

      it "denies the owner attaching his record to an unsaved universe, even one built as his" do
        record.universe = Universe.new(name: "Built in memory", owner: owner)

        expect(policy_class.new(owner, record).update?).to be(false)
        expect(policy_class.new(owner, build(factory, universe: Universe.new(name: "New", owner: owner))).create?)
          .to be(false)
      end

      it "ignores an in-memory change of the owner of the assigned universe" do
        record.universe = foreign_universe
        record.universe.owner = owner

        expect(policy_class.new(owner, record).update?).to be(false)
      end

      it "denies every right on a record whose universe does not exist" do
        orphan = build(factory, universe_id: Universe.maximum(:id).to_i + 1000)

        expect(all_rights(policy_class.new(owner, orphan))).to all(be(false))
      end
    end
  end
end
