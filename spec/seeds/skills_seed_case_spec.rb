require "rails_helper"

# Seed lookup ignores case: an existing skill spelled differently is kept as is
# (no rename, no duplicate, no unique-index error).
RSpec.describe "Seed of the skill pool with a differently cased existing skill" do
  it "keeps the existing skill untouched and does not fail" do
    existing = Skill.create!(name: "vision")

    expect { Rails.application.load_seed }.not_to raise_error

    expect(Skill.count).to eq(20)
    expect(existing.reload.name).to eq("vision")
    expect(Skill.where("lower(name) = 'vision'").count).to eq(1)
  end

  it "handles accented labels stored with another case" do
    Skill.create!(name: "ATHLÉTISME")

    expect { Rails.application.load_seed }.not_to raise_error
    expect(Skill.count).to eq(20)
  end
end
