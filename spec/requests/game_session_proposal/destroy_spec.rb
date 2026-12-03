require "rails_helper"

# Acceptance, criterion 8: the deletion removes the session and its answers only;
# a session of another table cannot be deleted through the URL of one's own party.
RSpec.describe "Session of a party: deletion", type: :request do
  include AccountsHelpers
  include GameSessionProposalHelpers

  # The clock is frozen before any `let!` or `before` hook runs, so that every
  # record, token and request date is checked against `now`, never the real date.
  around { |example| travel_to(now) { example.run } }

  let!(:table) { build_table(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:players) { table[2] }
  let(:other_party) { create(:party) }
  let(:other_gm) { create(:user).tap { |user| create(:party_membership, :game_master, party: other_party, user: user) } }
  let!(:first_session) { new_session(party, gm) }
  let!(:second_session) { new_session(party, gm, starts_at: Time.utc(2026, 11, 14, 18, 0)) }
  let!(:foreign_session) { new_session(other_party, other_gm) }

  before do
    create(:game_session_attendance, game_session: first_session, party_membership: players[0], status: "present")
    create(:game_session_attendance, game_session: second_session, party_membership: players[1], status: "absent")
    login(gm)
  end

  def delete_session(session, via: session.party)
    with_forgery_protection { send_json(:delete, member_path(session, via)) }
  end

  it "removes the session and its answers, and leaves the other sessions unchanged" do
    delete_session(first_session)

    expect(response).to have_http_status(:success)
    expect(GameSession.exists?(first_session.id)).to be(false)
    expect(GameSessionAttendance.where(game_session_id: first_session.id)).to be_empty
    expect(GameSession.exists?(second_session.id)).to be(true)
    expect(answer_of(second_session, players[1])).to eq("absent")
    expect(GameSession.exists?(foreign_session.id)).to be(true)
  end

  it "answers 404 and keeps the session of another table deleted through the URL of its own party" do
    delete_session(foreign_session, via: party)

    expect(response).to have_http_status(:not_found)
    expect(GameSession.exists?(foreign_session.id)).to be(true)
  end

  it "sends no e-mail" do
    ActionMailer::Base.deliveries.clear

    delete_session(first_session)
    perform_enqueued_jobs

    expect(deliveries).to be_empty
    expect(mail_jobs).to be_empty
  end
end
