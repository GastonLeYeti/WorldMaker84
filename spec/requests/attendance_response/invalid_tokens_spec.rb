require "rails_helper"

# Acceptance (ticket "Réponse de présence à une séance"), criterion 1: a forged
# token, a token of a session already started, a consumed token and a token of
# a deleted session get the very same response, record nothing and open no
# session. Contract: spec/support/attendance_response_helpers.rb.
RSpec.describe "Attendance link: every invalid token gets the same response", type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  let!(:table) { table_with_session(players: 4) }
  let(:game_session) { table[2] }
  let(:members) { table[3] }

  before { travel_to now }
  after { travel_back }

  it "answers identically for forged, expired, consumed and orphan tokens, records nothing and opens no session" do
    forged = SecureRandom.urlsafe_base64(48)
    expired = issue_token(game_session, members[0])
    consumed = issue_token(game_session, members[1])
    orphan_session = new_game_session(party: table[0], author: table[1])
    orphan = issue_token(orphan_session, members[2])

    follow_link(consumed)
    orphan_session.destroy!
    travel_to starts_at + 1.minute
    before = attendance_rows

    fingerprints = [ forged, expired, consumed, orphan ].map do |token|
      follow_link(token)
      fingerprint(token)
    end

    expect(fingerprints.uniq.size).to eq(1)
    expect(attendance_rows).to eq(before)
    expect(signed_in?).to be(false)
  end

  it "answers with the same response for a forged token and for a token of an unexpired but orphan session" do
    orphan_session = new_game_session(party: table[0], author: table[1])
    orphan = issue_token(orphan_session, members[0])
    orphan_session.destroy!

    follow_link(orphan)
    orphan_print = fingerprint(orphan)
    forged = SecureRandom.urlsafe_base64(48)
    follow_link(forged)

    expect(fingerprint(forged)).to eq(orphan_print)
    expect(attendance_rows).to be_empty
  end

  it "never reveals whether a token exists: the response does not mention the party, the session or a member" do
    token = issue_token(game_session, members[0])
    game_session.destroy!

    follow_link(token)

    text = response.body
    [ game_session.party.name, members[0].user.pseudo, members[0].user.email ].each { |secret| expect(text).not_to include(secret) }
  end

  it "does not hand out guessable tokens: long, distinct per issue, free of identifiers" do
    first = issue_token(game_session, members[0])
    second = issue_token(game_session, members[0])

    expect(first).not_to eq(second)
    expect(first.length).to be >= 32
    expect(first).not_to include(game_session.id.to_s.rjust(4, "0"))
  end
end
