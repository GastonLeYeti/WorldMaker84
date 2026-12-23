require "rails_helper"

# Personal combat channel: a player of the party only, his own stream only,
# receive-only.
RSpec.describe PlayerCombatChannel, type: :channel do
  let(:party) { create(:party, :ready) }
  let(:player) { member_of(party, :player) }

  def member_of(party, role) = create(:user).tap { |user| create(:party_membership, role, party: party, user: user) }

  def subscribe_as(user, party_id)
    stub_connection current_user: user
    subscribe(party_id: party_id)
  end

  it "streams a player of the party from his own personal stream only" do
    subscribe_as(player, party.id)

    expect(subscription).to be_confirmed
    expect(subscription.streams).to contain_exactly(described_class.stream_name(party.id, player.id))
  end

  it "accepts the game master of the party without any stream" do
    subscribe_as(member_of(party, :game_master), party.id)

    expect(subscription).to be_confirmed
    expect(subscription.streams).to be_empty
  end

  it "rejects a stranger, a player of another party and a forged party id" do
    other_party = create(:party, :ready)
    [ [ create(:user), party.id ], [ member_of(other_party, :player), party.id ],
      [ player, other_party.id ], [ player, { "id" => party.id } ] ].each do |user, party_id|
      subscribe_as(user, party_id)

      expect(subscription).to be_rejected
    end
  end

  it "exposes no action" do
    expect(described_class.public_instance_methods(false)).to contain_exactly(:subscribed)
  end
end
