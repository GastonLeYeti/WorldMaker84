require "rails_helper"

RSpec.describe Rules::CharacterSheet do
  describe ".skill_key" do
    it "ignores case, surrounding spaces and accents" do
      expect(described_class.skill_key("  PÉRCEPTION  ")).to eq("perception")
    end

    it "keeps inner spaces and distinct names apart" do
      expect(described_class.skill_key("Perception fine")).not_to eq(described_class.skill_key("Perception"))
    end
  end

  describe ".already_acquired?" do
    let(:race) { Struct.new(:own_skill).new("Équitation") }
    let(:job) { Struct.new(:own_skill).new("Tracking") }

    it "matches the racial skill and the job skill" do
      expect(described_class.already_acquired?("equitation ", race: race, job: job)).to be(true)
      expect(described_class.already_acquired?("TRACKING", race: race, job: job)).to be(true)
    end

    it "does not match another name" do
      expect(described_class.already_acquired?("Climbing", race: race, job: job)).to be(false)
    end
  end
end
