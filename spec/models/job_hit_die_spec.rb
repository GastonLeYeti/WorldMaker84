require "rails_helper"

# Acceptance specs for Trello Ll4LUP4e (hit die per job, option B), criterion 2.
#
# Contract: string column `jobs.hit_die`, allowed values "d6", "d8", "d10",
# "d12" only, required; a refused value is a validation error on :hit_die
# (never a database exception, never silently cast).
RSpec.describe "Hit die of a job", type: :model do
  def job_with_hit_die(value)
    build(:job, universe: create(:universe)).tap { |job| job.hit_die = value }
  end

  describe "criterion 2: un métier sans dé de vie, ou avec « d4 », « d20 » ou « 8 », est refusé par une erreur de validation" do
    [ nil, "", "d4", "d20", "8", 8, "1d8", "d7", "d100" ].each do |value|
      it "refuses the hit die #{value.inspect} with a validation error on :hit_die and saves nothing" do
        job = job_with_hit_die(value)

        expect { expect(job.save).to be(false) }.not_to change(Job, :count)
        expect(job.errors[:hit_die]).to be_present
        expect(job.errors.full_messages.join(" ")).not_to match(/translation missing/i)
      end
    end

    it "refuses to update an existing job to an invalid hit die and keeps the stored one" do
      job = create(:job, hit_die: "d10")

      expect(job.update(hit_die: "d20")).to be(false)
      expect(job.reload.hit_die).to eq("d10")
    end
  end

  describe "criterion 2: les valeurs d6, d8, d10 et d12 sont acceptées" do
    %w[d6 d8 d10 d12].each do |value|
      it "saves a job with the hit die #{value} and reads it back unchanged" do
        job = job_with_hit_die(value)

        expect(job.save).to be(true), job.errors.full_messages.inspect
        expect(Job.find(job.id).hit_die).to eq(value)
      end
    end
  end
end
