require "rails_helper"

# Follow-up of the security review on Armory: the consistency CHECK of the armories
# table also refuses a row with neither a kind nor a range type.
RSpec.describe "Armory kind / range type database check", type: :model do
  let(:universe) { create(:universe) }

  def insert_armory(kind:, range_type:)
    Armory.insert!({ universe_id: universe.id, name: "Objet #{SecureRandom.hex(3)}", kind: kind, range_type: range_type })
  end

  def refused?(**attributes)
    Armory.transaction(requires_new: true) { insert_armory(**attributes) }
    false
  rescue ActiveRecord::StatementInvalid
    true
  end

  it "refuses a row with neither a kind nor a range type" do
    expect(refused?(kind: nil, range_type: nil)).to be(true)
  end

  it "still accepts a kind alone, or a range type alone" do
    expect(refused?(kind: "melee", range_type: nil)).to be(false)
    expect(refused?(kind: nil, range_type: "targeted")).to be(false)
  end
end
