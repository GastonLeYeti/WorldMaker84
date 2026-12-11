require "rails_helper"

RSpec.describe GameSessionPlanning, ".change (follow-up setting)" do
  let(:now) { Time.utc(2026, 10, 20, 12, 0) }
  let(:party) { create(:party) }
  let(:gm) { create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) } }

  def propose(**attributes)
    described_class.propose(
      party: party, author: gm, now: now,
      attributes: { starts_at: now + 10.days, duration_minutes: 120, location: "online" }.merge(attributes)
    )
  end

  it "refuses to turn the follow-up off after the proposal" do
    game_session = propose
    result = described_class.change(game_session: game_session, attributes: { follow_up_enabled: false }, now: now)

    expect(result.errors[:follow_up_enabled]).to be_present
    expect(game_session.reload.follow_up_enabled).to be(true)
  end

  it "queues the follow-up job once when it is turned on after the proposal" do
    game_session = propose(follow_up_enabled: false)

    expect do
      described_class.change(game_session: game_session, attributes: { follow_up_enabled: true }, now: now)
    end.to have_enqueued_job(GameSessionReminderJob).with(game_session.id, "follow_up", game_session.starts_at.to_i).exactly(:once)
  end
end
