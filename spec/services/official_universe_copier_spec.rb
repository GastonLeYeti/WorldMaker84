require "rails_helper"

# Acceptance (Trello xMFLTowN "Copie d'un univers officiel dans un univers
# propre au MJ (copie indépendante, seed jamais modifié)").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - `OfficialUniverseCopier.call(universe_id:, owner:)` copies the official
#   universe identified by `universe_id` (an id, as received from a request)
#   into a new Universe owned by `owner` (a User) and returns that Universe.
# - The source is looked up among official universes only: any other id
#   (universe of another game master, non official universe of the owner,
#   unknown id) raises ActiveRecord::RecordNotFound (404) and creates nothing.
# - The copy holds new records only: its races, jobs and armories, and the
#   armory restrictions (`allowed_races` / `allowed_jobs`) pointing to the
#   copied races and jobs. The official universe is never written.
# - The copy is atomic: an error raised by the database while copying
#   propagates (ActiveRecord::StatementInvalid) and leaves nothing behind.
# - Creatures are out of scope of this ticket and are not checked here.
RSpec.describe "OfficialUniverseCopier", type: :model do
  include ActiveSupport::Testing::TimeHelpers

  # Resolved at call time so that a missing service fails the examples, not the file.
  def copier = "OfficialUniverseCopier".constantize

  # Columns that legitimately differ between an official record and its copy.
  def technical_columns = %w[id universe_id source_universe_id created_at updated_at]

  let(:game_master) { create(:user) }
  let(:official) { create(:universe, :official, name: "Fantasy médiévale") }

  # Official referential: two races, two jobs, one restricted item, one free item.
  let!(:elf) do
    create(:race, universe: official, name: "Elfe", own_skill: "Sees in the dark.",
                  dexterity_modifier: 2, strength_modifier: -1)
  end
  let!(:dwarf) do
    create(:race, universe: official, name: "Nain", own_skill: "Resists poison.", constitution_modifier: 2)
  end
  let!(:ranger) do
    create(:job, universe: official, name: "Rôdeur", own_skill: "Tracks prey.", hit_die: "d10",
                 dexterity_modifier: 3, charisma_modifier: -1)
  end
  let!(:smith) do
    create(:job, universe: official, name: "Forgeron", own_skill: "Repairs weapons.", hit_die: "d8",
                 strength_modifier: 1)
  end
  let!(:longbow) do
    create(:armory, universe: official, name: "Arc long", kind: "ranged", range_type: "targeted",
                    damage: "1d8", range: 12, rarity: "rare",
                    all_races: false, allowed_races: [ elf ], all_jobs: false, allowed_jobs: [ ranger ])
  end
  let!(:axe) do
    create(:armory, :melee, universe: official, name: "Hache", damage: "1d6+1", rarity: "common")
  end

  def copy_for(user) = copier.call(universe_id: official.id, owner: user)

  # Every stored value of a universe and of its referential, restrictions included.
  def snapshot(universe)
    universe.reload
    {
      universe: universe.attributes,
      races: Race.where(universe_id: universe.id).order(:id).map(&:attributes),
      jobs: Job.where(universe_id: universe.id).order(:id).map(&:attributes),
      armories: Armory.where(universe_id: universe.id).order(:id).map(&:attributes),
      armory_races: ArmoryRace.joins(:armory).where(armories: { universe_id: universe.id })
                              .order(:id).map(&:attributes),
      armory_jobs: ArmoryJob.joins(:armory).where(armories: { universe_id: universe.id })
                            .order(:id).map(&:attributes)
    }
  end

  # Business values of the records of +model+ in +universe+, by name.
  def business_values(model, universe)
    model.where(universe_id: universe.id).order(:name).map { |record| record.attributes.except(*technical_columns) }
  end

  def referential_counts
    [ Universe.count, Race.count, Job.count, Armory.count, ArmoryRace.count, ArmoryJob.count ]
  end

  describe "criterion 1: given a universe of another game master, a non official universe or an unknown id, " \
           "when a game master asks for its copy" do
    it "refuses the universe of another game master with a 404 (RecordNotFound) and creates no universe" do
      foreign = create(:universe, owner: create(:user))
      create(:race, universe: foreign)
      before = referential_counts

      expect { copier.call(universe_id: foreign.id, owner: game_master) }
        .to raise_error(ActiveRecord::RecordNotFound)
      expect(referential_counts).to eq(before)
      expect(Universe.where(owner: game_master)).to be_empty
    end

    it "refuses a non official universe of the game master himself and creates no universe" do
      own = create(:universe, owner: game_master)
      create(:job, universe: own)
      before = referential_counts

      expect { copier.call(universe_id: own.id, owner: game_master) }.to raise_error(ActiveRecord::RecordNotFound)
      expect(referential_counts).to eq(before)
      expect(Universe.where(owner: game_master)).to eq([ own ])
    end

    it "refuses an unknown id and creates no universe" do
      before = referential_counts
      unknown_id = Universe.maximum(:id).to_i + 1_000

      expect { copier.call(universe_id: unknown_id, owner: game_master) }
        .to raise_error(ActiveRecord::RecordNotFound)
      expect(referential_counts).to eq(before)
    end
  end

  describe "criterion 2: given an official universe and its copy by a game master, " \
           "when a race, a job or an item of the copy is modified or deleted" do
    let!(:copy) { copy_for(game_master) }
    let!(:other_copy) { copy_for(create(:user)) }
    let!(:official_before) { snapshot(official) }
    let!(:other_copy_before) { snapshot(other_copy) }

    it "leaves the official universe and every other copy strictly unchanged (content and updated_at) " \
       "after modifications" do
      travel 1.hour do
        Race.find_by!(universe_id: copy.id, name: "Elfe").update!(name: "Elfe noir", dexterity_modifier: 4)
        Job.find_by!(universe_id: copy.id, name: "Rôdeur").update!(own_skill: "Hunts at night.", hit_die: "d12")
        copied_bow = Armory.find_by!(universe_id: copy.id, name: "Arc long")
        copied_bow.update!(damage: "2d8", allowed_races: Race.where(universe_id: copy.id).to_a)
      end

      expect(snapshot(official)).to eq(official_before)
      expect(snapshot(other_copy)).to eq(other_copy_before)
    end

    it "leaves the official universe and every other copy strictly unchanged (content and updated_at) " \
       "after deletions" do
      travel 1.hour do
        Armory.find_by!(universe_id: copy.id, name: "Arc long").destroy!
        Armory.find_by!(universe_id: copy.id, name: "Hache").destroy!
        Race.find_by!(universe_id: copy.id, name: "Nain").destroy!
        Job.find_by!(universe_id: copy.id, name: "Forgeron").destroy!
      end

      expect(snapshot(official)).to eq(official_before)
      expect(snapshot(other_copy)).to eq(other_copy_before)
      expect(Race.where(universe_id: official.id).count).to eq(2)
      expect(Armory.where(universe_id: official.id).count).to eq(2)
    end
  end

  describe "criterion 3: given an official universe holding restricted items, when a game master copies it" do
    let!(:official_before) { snapshot(official) }
    let!(:copy) { copy_for(game_master) }

    it "returns a persisted universe owned by this game master, not official" do
      expect(copy).to be_a(Universe).and be_persisted
      copy.reload
      expect(copy.owner).to eq(game_master)
      expect(copy.official).to be(false)
      expect(copy.id).not_to eq(official.id)
    end

    it "holds as many races, jobs and items as the official universe, with the same values" do
      expect(business_values(Race, copy)).to eq(business_values(Race, official))
      expect(business_values(Job, copy)).to eq(business_values(Job, official))
      expect(business_values(Armory, copy)).to eq(business_values(Armory, official))
      expect(business_values(Race, copy).size).to eq(2)
      expect(business_values(Armory, copy).size).to eq(2)
    end

    it "shares no record with the official universe, which keeps all of its own" do
      expect(Race.where(universe_id: copy.id).ids & [ elf.id, dwarf.id ]).to be_empty
      expect(Job.where(universe_id: copy.id).ids & [ ranger.id, smith.id ]).to be_empty
      expect(Armory.where(universe_id: copy.id).ids & [ longbow.id, axe.id ]).to be_empty

      copied_item_ids = Armory.where(universe_id: copy.id).ids
      expect(ArmoryRace.where(armory_id: copied_item_ids).ids & longbow.armory_races.ids).to be_empty
      expect(ArmoryJob.where(armory_id: copied_item_ids).ids & longbow.armory_jobs.ids).to be_empty
      expect(snapshot(official)).to eq(official_before)
    end
  end

  describe "criterion 4: given an official item restricted to some races and some jobs, " \
           "when the universe is copied" do
    let!(:copy) { copy_for(game_master) }
    let(:copied_bow) { Armory.find_by!(universe_id: copy.id, name: "Arc long") }

    it "keeps a list restriction (not 'all') on both axes" do
      expect(copied_bow.all_races).to be(false)
      expect(copied_bow.all_jobs).to be(false)
    end

    it "references only races of the copy, never those of the official universe" do
      allowed = copied_bow.allowed_races.to_a
      expect(allowed.map(&:name)).to eq([ "Elfe" ])
      expect(allowed.map(&:universe_id)).to all(eq(copy.id))
      expect(allowed.map(&:id)).not_to include(elf.id, dwarf.id)
    end

    it "references only jobs of the copy, never those of the official universe" do
      allowed = copied_bow.allowed_jobs.to_a
      expect(allowed.map(&:name)).to eq([ "Rôdeur" ])
      expect(allowed.map(&:universe_id)).to all(eq(copy.id))
      expect(allowed.map(&:id)).not_to include(ranger.id, smith.id)
    end

    it "keeps the copied item valid and equippable only within the copy" do
      copied_elf = Race.find_by!(universe_id: copy.id, name: "Elfe")
      copied_smith = Job.find_by!(universe_id: copy.id, name: "Forgeron")
      expect(copied_bow).to be_valid
      expect(copied_bow.equippable_by?(race: copied_elf, job: copied_smith)).to be(true)
      expect(copied_bow.equippable_by?(race: elf, job: smith)).to be(false)
    end
  end

  describe "criterion 5: given an error raised while copying (injected by the test), when the copy fails" do
    # Installs a database trigger that rejects every new row of +table+, so the
    # failure happens inside the copy whatever the implementation. The trigger
    # is created inside the example transaction and disappears with it.
    def fail_inserts_into(table)
      connection = ActiveRecord::Base.connection
      connection.execute(<<~SQL)
        CREATE FUNCTION acceptance_reject_copy() RETURNS trigger AS $$
        BEGIN
          RAISE EXCEPTION 'acceptance copy failure';
        END;
        $$ LANGUAGE plpgsql;
      SQL
      connection.execute(<<~SQL)
        CREATE TRIGGER acceptance_reject_copy BEFORE INSERT ON #{connection.quote_table_name(table)}
        FOR EACH ROW EXECUTE FUNCTION acceptance_reject_copy();
      SQL
    end

    def expect_nothing_left_behind(before)
      expect(referential_counts).to eq(before)
      expect(Universe.where(owner: game_master)).to be_empty
      expect(Race.where.not(universe_id: official.id)).to be_empty
      expect(Job.where.not(universe_id: official.id)).to be_empty
      expect(Armory.where.not(universe_id: official.id)).to be_empty
    end

    it "leaves no universe, race, job nor item when the last step (item restrictions) fails" do
      before = referential_counts
      fail_inserts_into("armory_races")

      expect { copy_for(game_master) }.to raise_error(ActiveRecord::StatementInvalid, /acceptance copy failure/)
      expect_nothing_left_behind(before)
    end

    it "leaves no universe, race, job nor item when an intermediate step (jobs) fails" do
      before = referential_counts
      fail_inserts_into("jobs")

      expect { copy_for(game_master) }.to raise_error(ActiveRecord::StatementInvalid, /acceptance copy failure/)
      expect_nothing_left_behind(before)
    end
  end
end
