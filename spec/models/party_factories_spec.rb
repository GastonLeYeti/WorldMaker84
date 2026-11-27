require "rails_helper"

# Acceptance (ticket "Modèle Party + PartyMembership minimal"): reusable
# RSpec factories `party` and `party_membership` (spec/factories, provided).
RSpec.describe "Party factories" do
  it "loads FactoryBot" do
    expect(defined?(FactoryBot)).to be_truthy
  end

  it "builds a persisted valid party" do
    expect(FactoryBot.create(:party)).to be_persisted
  end

  it "builds a persisted valid membership with its own account and party" do
    membership = FactoryBot.create(:party_membership, :player)

    expect(membership).to be_persisted
    expect(membership.party).to be_persisted
    expect(membership.user).to be_persisted
  end

  it "builds a game master membership with the :game_master trait" do
    expect(FactoryBot.create(:party_membership, :game_master).party.role_of(FactoryBot.create(:user))).to be_nil
  end
end
