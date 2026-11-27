require "rails_helper"

RSpec.describe PartyCancellation do
  let(:party) { create(:party, status: "generating") }

  it "deletes the party with its sessions, answers and TV link" do
    session = create(:game_session, party: party)
    create(:game_session_attendance, game_session: session)
    TvLink.create!(party: party, secret_digest: TvLink.digest_of(TvLink.generate_secret), expires_at: 12.hours.from_now)

    expect(described_class.new(party).call).to be(true)
    expect([ Party, GameSession, GameSessionAttendance, TvLink, PartyMembership ].map(&:count)).to eq([ 0, 0, 0, 0, 0 ])
  end

  it "does nothing once the party is no longer generating" do
    party.update!(status: "ready")

    expect(described_class.new(party).call).to be(false)
    expect(Party.exists?(party.id)).to be(true)
  end
end
