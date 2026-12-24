require "rails_helper"

# Acceptance, criterion 2: without a recorded answer the game master is
# "présent", never "sans réponse", wherever his answer is read. Contract:
# spec/support/gm_attendance_helpers.rb.
RSpec.describe "Attendance answer of the game master: present by default", type: :request do
  include AccountsHelpers
  include GmAttendanceHelpers

  around { |example| travel_to(now) { with_forgery_protection { example.run } } }

  let!(:table) { table_with_session(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:players) { table[3] }

  it "shows him \"présent\" to a player, in the nominative detail and in the counts, without any e-mail address" do
    sign_in_as(players[0].user)
    entry = planning_entry(game_session)

    expect(entry.fetch("members")).to include({ "pseudo" => gm.pseudo, "readable_id" => gm.readable_id, "status" => "present" })
    expect(entry.fetch("counts")).to eq({ "present" => 1, "maybe" => 0, "absent" => 0, "no_response" => 2 })
    expect_no_email_address_of(gm, *players.map(&:user))
  end

  it "gives him \"present\" when he reads his own answer, never null, and creates no record" do
    sign_in_as(gm)

    expect(own_answer_body(game_session)).to eq({ "status" => "present" })
    expect(attendance_rows).to be_empty
  end

  it "keeps a player without answer \"sans réponse\" (null) when he reads his own answer" do
    sign_in_as(players[0].user)

    expect(own_answer_body(game_session)).to eq({ "status" => nil })
  end

  it "depends on the role in the party of the session: the same account is null where he only plays" do
    played_session = table_with_session(players: 0)[2]
    create(:party_membership, :player, party: played_session.party, user: gm)
    sign_in_as(gm)

    expect(own_answer_body(played_session)).to eq({ "status" => nil })
    expect(own_answer_body(game_session)).to eq({ "status" => "present" })
  end
end
