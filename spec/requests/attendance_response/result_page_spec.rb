require "rails_helper"

# Acceptance, criterion 4: following a valid link reveals nothing about other
# members, other parties or e-mail addresses, opens no session, and records the
# answer of the member for the session.
RSpec.describe "Attendance link: result page and confidentiality", type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  let!(:table) { table_with_session(players: 3) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:member) { table[3][0] }
  let(:others) { table[3][1..] }
  let!(:other_party) { create(:party, name: "Table Secrète des Ombres") }

  before do
    travel_to now
    create(:party_membership, :player, party: other_party, user: member.user)
  end

  after { travel_back }

  it "records the answer of the member for the session, and only that" do
    follow_link(issue_token(game_session, member, status_key(:present)))

    expect(attendance_rows).to eq([ [ game_session.id, member.id, status_key(:present) ] ])
  end

  it "shows no pseudo of another member, no e-mail address and no name of another party" do
    follow_link(issue_token(game_session, member, status_key(:present)))

    forbidden = others.flat_map { |other| [ other.user.pseudo, other.user.email ] } +
                [ gm.pseudo, gm.email, member.user.email, other_party.name ]
    forbidden.each { |secret| expect(response.body).not_to include(secret) }
  end

  it "leaves the visitor unauthenticated: no session, no access to the signed-in pages" do
    follow_link(issue_token(game_session, member, status_key(:present)))

    expect(signed_in?).to be(false)
    get "/profil"
    expect(response).to redirect_to("/users/sign_in")
    get "/dashboard"
    expect(response).to redirect_to("/users/sign_in")
  end

  it "does not sign in a visitor already signed in as someone else, nor change that session" do
    stranger = create(:user)
    sign_in_as(stranger)

    follow_link(issue_token(game_session, member, status_key(:present)))

    get "/profil"
    expect(response.body).to include(stranger.pseudo)
    expect(response.body).not_to include(member.user.pseudo)
  end
end
