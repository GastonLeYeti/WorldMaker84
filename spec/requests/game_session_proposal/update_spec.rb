require "rails_helper"

# Acceptance, criteria 6 and 7: a change that touches neither the date nor the
# hour keeps the answers and sends nothing; a change of date resets every answer
# and sends a new e-mail, with new tokens, to each player concerned. The reminder
# setting is on by default and stored as given.
RSpec.describe "Session of a party: modification and reminder setting", type: :request do
  include AccountsHelpers
  include GameSessionProposalHelpers

  # The clock is frozen before any `let!` or `before` hook runs, so that every
  # record, token and request date is checked against `now`, never the real date.
  around { |example| travel_to(now) { example.run } }

  let!(:table) { build_table(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:players) { table[2] }
  let!(:game_session) { new_session(party, gm) }
  let!(:old_token) { issue_old_token }

  before do
    create(:game_session_attendance, game_session: game_session, party_membership: players[0], status: "present")
    create(:game_session_attendance, game_session: game_session, party_membership: players[1], status: "maybe")
    ActionMailer::Base.deliveries.clear
    login(gm)
  end

  def issue_old_token = GameSessionResponseToken.issue(game_session: game_session, party_membership: players[0], status: "present")

  def patch_session(attributes)
    with_forgery_protection { send_json(:patch, member_path(game_session), params: { game_session: attributes }) }
  end

  it "keeps both answers and sends no e-mail when only the message changes" do
    patch_session(message: "Apportez des dés")
    perform_enqueued_jobs

    expect(response).to have_http_status(:success)
    expect(game_session.reload.message).to eq("Apportez des dés")
    expect(answer_of(game_session, players[0])).to eq("present")
    expect(answer_of(game_session, players[1])).to eq("maybe")
    expect(mail_jobs).to be_empty
    expect(deliveries).to be_empty
  end

  it "resets every answer to \"sans réponse\" when the date changes" do
    patch_session(starts_at: "2026-11-14T19:00:00+01:00")

    expect(response).to have_http_status(:success)
    expect(game_session.reload.starts_at.utc).to eq(Time.utc(2026, 11, 14, 18, 0))
    expect(answer_of(game_session, players[0])).to be_nil
    expect(answer_of(game_session, players[1])).to be_nil
  end

  it "resets every answer when only the hour changes" do
    patch_session(starts_at: "2026-11-07T21:00:00+01:00")

    expect(answer_of(game_session, players[0])).to be_nil
    expect(answer_of(game_session, players[1])).to be_nil
  end

  it "sends a new e-mail to each player when the date changes, with new tokens" do
    patch_session(starts_at: "2026-11-14T19:00:00+01:00")
    expect(deliveries).to be_empty
    perform_enqueued_jobs

    expect(recipients).to match_array(players.map { |member| member.user.email })
    tokens = deliveries.flat_map { |mail| tokens_of(mail) }
    expect(tokens.uniq.size).to eq(4)
    expect(tokens).not_to include(old_token)
    expect(tokens.map { |token| usable_status(token) }).to all(be_present)
  end

  describe "reminder setting (follow-up of the players who have not answered)" do
    it "is on when the game master does not give it" do
      with_forgery_protection { send_json(:post, collection_path(party), params: proposal) }

      expect(GameSession.where.not(id: game_session.id).sole.follow_up_enabled).to be(true)
    end

    it "is off when the game master turns it off" do
      with_forgery_protection { send_json(:post, collection_path(party), params: proposal(follow_up_enabled: false)) }

      expect(GameSession.where.not(id: game_session.id).sole.follow_up_enabled).to be(false)
    end
  end
end
