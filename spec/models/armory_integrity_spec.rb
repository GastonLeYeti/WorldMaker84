require "rails_helper"

# Referential integrity of the arsenal (developer specs, complementing the
# acceptance specs of armory_spec.rb).
RSpec.describe Armory, type: :model do
  let(:universe) { create(:universe) }
  let(:race) { create(:race, universe: universe) }
  let(:job) { create(:job, universe: universe) }

  it "blocks the deletion of a race listed by an armory" do
    create(:armory, universe: universe, all_races: false, allowed_races: [ race ])

    expect(race.destroy).to be(false)
    expect(Race.exists?(race.id)).to be(true)
  end

  it "blocks the deletion of a job listed by an armory" do
    create(:armory, universe: universe, all_jobs: false, allowed_jobs: [ job ])

    expect(job.destroy).to be(false)
    expect(Job.exists?(job.id)).to be(true)
  end

  it "blocks the deletion of a universe that holds an armory" do
    create(:armory, universe: universe)

    expect(universe.destroy).to be(false)
  end

  it "deletes the restriction rows with the armory, keeping races and jobs" do
    armory = create(:armory, universe: universe, all_races: false, allowed_races: [ race ],
                             all_jobs: false, allowed_jobs: [ job ])

    expect { armory.destroy }.to change(ArmoryRace, :count).by(-1).and change(ArmoryJob, :count).by(-1)
    expect([ Race.exists?(race.id), Job.exists?(job.id) ]).to eq([ true, true ])
  end

  it "refuses a list restriction without any listed race, and a list on an 'all' restriction" do
    expect(build(:armory, universe: universe, all_races: false)).not_to be_valid
    expect(build(:armory, universe: universe, all_jobs: true, allowed_jobs: [ job ])).not_to be_valid
  end

  it "rejects a range type outside the enum at the database level" do
    armory = create(:armory, universe: universe)

    expect { armory.update_columns(range_type: "melee") }.to raise_error(ActiveRecord::StatementInvalid)
  end
end
