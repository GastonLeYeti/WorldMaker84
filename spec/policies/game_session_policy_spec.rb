require "rails_helper"

RSpec.describe GameSessionPolicy do
  let(:game_session) { create(:game_session) }
  let(:player) { create(:party_membership, :player, party: game_session.party).user }
  let(:outsider) { create(:party_membership, :player).user }

  it "lets any member of the party read and answer, game master included" do
    [ player, game_session.author ].each do |user|
      expect(described_class.new(user, game_session)).to have_attributes(show?: true, answer?: true)
    end
  end

  it "denies a visitor and a member of another party" do
    [ nil, outsider ].each do |user|
      expect(described_class.new(user, game_session)).to have_attributes(show?: false, answer?: false)
    end
  end

  it "scopes the sessions to the parties of the user" do
    other_session = create(:game_session)

    expect(described_class::Scope.new(player, GameSession).resolve).to contain_exactly(game_session)
    expect(described_class::Scope.new(nil, GameSession).resolve).to be_empty
    expect(other_session).to be_persisted
  end
end
