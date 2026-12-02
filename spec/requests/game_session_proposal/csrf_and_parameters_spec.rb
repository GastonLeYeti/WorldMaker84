require "rails_helper"

# Acceptance, criterion 2: a mutation without a valid CSRF token is rejected and
# changes nothing; the party comes from the URL and the author is the signed-in
# game master, whatever party_id / author_id / proposed_by_id are forged.
RSpec.describe "Session of a party: CSRF and forged parameters", type: :request do
  include AccountsHelpers
  include GameSessionProposalHelpers

  # The clock is frozen before any `let!` or `before` hook runs, so that every
  # record, token and request date is checked against `now`, never the real date.
  around { |example| travel_to(now) { example.run } }

  let!(:table) { build_table(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:other_party) { create(:party) }
  let(:other_gm) { create(:user).tap { |user| create(:party_membership, :game_master, party: other_party, user: user) } }
  let!(:game_session) { new_session(party, gm) }

  before do
    other_gm
    login(gm)
  end

  it "rejects a creation, a modification and a deletion without a valid token and changes nothing" do
    before_state = snapshot

    with_forgery_protection do
      send_json(:post, collection_path(party), params: proposal, token: nil)
      expect(response).to have_http_status(:unprocessable_content)
      send_json(:patch, member_path(game_session), params: { game_session: { message: "Piraté" } }, token: "forged")
      expect(response).to have_http_status(:unprocessable_content)
      send_json(:delete, member_path(game_session), token: nil)
      expect(response).to have_http_status(:unprocessable_content)
    end

    expect(snapshot).to eq(before_state)
    expect(enqueued_jobs).to be_empty
  end

  it "creates the session on the party of the URL with the signed-in game master as author, whatever is forged" do
    forged = proposal(party_id: other_party.id, author_id: other_gm.id, proposed_by_id: other_gm.id)

    with_forgery_protection { send_json(:post, collection_path(party), params: forged.merge(party_id: other_party.id)) }

    expect(response).to have_http_status(:success)
    created = GameSession.where.not(id: game_session.id).sole
    expect(created.party_id).to eq(party.id)
    expect(created.author_id).to eq(gm.id)
    expect(GameSession.where(party_id: other_party.id)).to be_empty
  end

  it "does not let a modification move a session to another party or change its author" do
    with_forgery_protection do
      send_json(:patch, member_path(game_session),
                params: { game_session: { message: "Autre", party_id: other_party.id, author_id: other_gm.id } })
    end

    game_session.reload
    expect(game_session.party_id).to eq(party.id)
    expect(game_session.author_id).to eq(gm.id)
  end
end
