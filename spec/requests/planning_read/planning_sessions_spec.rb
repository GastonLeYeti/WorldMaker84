require "rails_helper"

# Acceptance specs of the server read of the Planning: sessions of every table
# of the signed-in account (upcoming and by month), allow-list projection,
# isolation by membership. Contract: spec/support/planning_read_helpers.rb.
RSpec.describe "Planning read: sessions of every table of the account", type: :request do
  include PlanningReadHelpers

  let(:now) { Time.utc(2026, 11, 20, 12, 0) }

  before { travel_to now }
  after { travel_back }

  describe "criterion 1: isolation by membership, forged parameters have no effect" do
    let(:account) { create(:user) }
    let!(:led) { party_led_by(account) }
    let!(:played) { party_led_by.tap { |party| join_as_player(party, account) } }
    let!(:foreign) { party_led_by(name: "Forbidden Table Q") }
    let!(:foreign_member) { join_as_player(foreign).user }
    let!(:own_sessions) { [ session_on(led, starts_at: Time.utc(2026, 11, 25, 18)), session_on(played, starts_at: Time.utc(2026, 11, 27, 18)) ] }
    let!(:foreign_session) { session_on(foreign, starts_at: Time.utc(2026, 11, 26, 18)) }
    let(:forged) { { party_id: foreign.id, user_id: foreign_member.id } }

    def expect_nothing_of_the_foreign_table
      expect(response).to have_http_status(:ok)
      expect(session_ids).not_to include(foreign_session.id)
      expect(response.body).not_to include("Forbidden Table Q")
    end

    it "A reading his upcoming sessions gets his own tables and nothing of Q, even with a forged party_id or user_id" do
      sign_in_as(account)

      read_upcoming
      expect_nothing_of_the_foreign_table
      expect(session_ids).to match_array(own_sessions.map(&:id))

      read_upcoming(**forged)
      expect_nothing_of_the_foreign_table
      expect(session_ids).to match_array(own_sessions.map(&:id))
    end

    it "A reading a month gets nothing of Q, even with a forged party_id or user_id" do
      sign_in_as(account)

      read_month("2026-11", **forged)

      expect_nothing_of_the_foreign_table
      expect(session_ids).to match_array(own_sessions.map(&:id))
    end

    it "a member of the other table only (joueur d'une autre table) reads Q and nothing of A's tables" do
      sign_in_as(foreign_member)

      read_upcoming(party_id: led.id, user_id: account.id)

      expect(response).to have_http_status(:ok)
      expect(session_ids).to eq([ foreign_session.id ])
    end

    it "an account member of no table (étranger) reads no session, even with forged parameters" do
      sign_in_as(create(:user))

      read_upcoming(**forged)
      expect(response).to have_http_status(:ok)
      expect(sessions_json).to eq([])

      read_month("2026-11", **forged)
      expect(response).to have_http_status(:ok)
      expect(sessions_json).to eq([])
    end

    it "the visitor who is not signed in is sent to the sign-in page (or 401) and receives no session" do
      [ -> { read_upcoming }, -> { read_month("2026-11", **forged) } ].each do |read|
        read.call

        expect(response.status).to eq(401).or eq(302)
        expect(response.location).to include("/users/sign_in") if response.redirect?
        [ *own_sessions, foreign_session ].each { |game_session| expect(response.body).not_to include(game_session.party.name) }
        expect(response.body).not_to include("starts_at")
      end
    end
  end

  describe "criterion 2: no e-mail address, allow-list keys only" do
    let!(:party) { party_led_by }
    let!(:players) { Array.new(3) { join_as_player(party) } }
    let!(:game_session) { session_on(party, starts_at: Time.utc(2026, 11, 28, 18), message: "Bring dice and snacks") }

    before do
      answer(game_session, players[0], :present)
      answer(game_session, players[1], :absent)
      sign_in_as(players[2].user)
      read_upcoming
    end

    it "the response contains no e-mail address of the game master or of the players, nor any \"@\"" do
      expect(response).to have_http_status(:ok)
      [ gm_of(party), *players.map(&:user) ].each { |user| expect(response.body).not_to include(user.email) }
      expect(response.body).not_to include("@")
    end

    it "each member appears only by pseudo, readable identifier and answer state" do
      members = session_json(game_session).fetch("members")

      expect(members.map(&:keys)).to all(match_array(PlanningReadHelpers::MEMBER_KEYS))
      expect(members.map { |member| member.fetch("readable_id") })
        .to match_array([ gm_of(party), *players.map(&:user) ].map(&:readable_id))
      expect(members.map { |member| member.fetch("pseudo") })
        .to match_array([ gm_of(party), *players.map(&:user) ].map(&:pseudo))
    end

    it "no key outside the allow-list appears for a session, a party, the counts or the body" do
      entry = session_json(game_session)

      expect(body_json.keys - PlanningReadHelpers::TOP_LEVEL_KEYS).to be_empty
      expect(entry.keys).to match_array(PlanningReadHelpers::SESSION_KEYS)
      expect(entry.fetch("party").keys).to match_array(PlanningReadHelpers::PARTY_KEYS)
      expect(entry.fetch("counts").keys).to match_array(PlanningReadHelpers::COUNT_KEYS)
      expect(entry).to include("duration_minutes" => 180, "location" => online, "location_details" => nil,
                               "message" => "Bring dice and snacks", "party" => { "id" => party.id, "name" => party.name })
    end
  end

  describe "criterion 3: every member of the table sees who answered what" do
    let!(:party) { party_led_by }
    let!(:players) { Array.new(4) { join_as_player(party) } }
    let!(:game_session) { session_on(party, starts_at: Time.utc(2026, 11, 28, 18)) }
    let(:expected_members) do
      j1, j2, j3, j4 = players.map(&:user)
      { j1.readable_id => status_key(:present), j2.readable_id => status_key(:maybe), j3.readable_id => status_key(:absent),
        j4.readable_id => nil, gm_of(party).readable_id => status_key(:present) }
    end
    let(:expected_counts) { { "present" => 2, "maybe" => 1, "absent" => 1, "no_response" => 1 } }

    before do
      answer(game_session, players[0], :present)
      answer(game_session, players[1], :maybe)
      answer(game_session, players[2], :absent)
    end

    def detail_of(entry) = entry.fetch("members").to_h { |member| [ member.fetch("readable_id"), member.fetch("status") ] }

    it "the game master and J4 get the same nominative detail (J4 sans réponse, GM present by default) and the same counts" do
      sign_in_as(gm_of(party))
      read_upcoming
      gm_entry = session_json(game_session)

      switch_to(players[3].user)
      read_upcoming
      player_entry = session_json(game_session)

      expect(detail_of(gm_entry)).to eq(expected_members)
      expect(detail_of(player_entry)).to eq(expected_members)
      expect(gm_entry.fetch("counts")).to eq(expected_counts)
      expect(player_entry.fetch("counts")).to eq(expected_counts)
    end

    it "J4 sees his own answer as \"sans réponse\" (null), never \"absent\"; the game master sees himself present" do
      sign_in_as(players[3].user)
      read_upcoming
      expect(session_json(game_session).fetch("own_status")).to be_nil

      switch_to(gm_of(party))
      read_upcoming
      expect(session_json(game_session).fetch("own_status")).to eq(status_key(:present))
    end
  end

  describe "criterion 4: upcoming sessions only, sorted, with role, party name and UTC ISO 8601 start" do
    let(:account) { create(:user) }
    let!(:led) { party_led_by(account, name: "Led Table P1") }
    let!(:played) { party_led_by(name: "Played Table P2").tap { |party| join_as_player(party, account) } }
    let!(:later) { session_on(played, starts_at: Time.utc(2026, 12, 5, 18)) }
    let!(:past) { session_on(led, starts_at: Time.utc(2026, 11, 10, 18)) }
    let!(:sooner) { session_on(led, starts_at: Time.utc(2026, 11, 28, 18)) }

    before do
      sign_in_as(account)
      read_upcoming
    end

    it "returns only the two upcoming sessions, sorted by ascending start" do
      expect(response).to have_http_status(:ok)
      expect(session_ids).to eq([ sooner.id, later.id ])
    end

    it "gives the role of A on each table (gm on P1, player on P2) and the name of its party" do
      expect(session_json(sooner)).to include("role" => role_key(:gm))
      expect(session_json(sooner).fetch("party")).to include("id" => led.id, "name" => "Led Table P1")
      expect(session_json(later)).to include("role" => role_key(:player))
      expect(session_json(later).fetch("party")).to include("id" => played.id, "name" => "Played Table P2")
    end

    it "gives the start in UTC, ISO 8601 format (suffix Z or +00:00)" do
      { sooner => Time.utc(2026, 11, 28, 18), later => Time.utc(2026, 12, 5, 18) }.each do |game_session, expected|
        starts_at = session_json(game_session).fetch("starts_at")

        expect(starts_at).to match(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|\+00:00)\z/)
        expect(Time.iso8601(starts_at)).to eq(expected)
      end
    end
  end

  describe "criterion 5: sessions of a month, UTC bounds, invalid month refused" do
    let(:account) { create(:user) }
    let!(:party) { party_led_by(account) }
    let!(:sessions) do
      [ Time.utc(2026, 10, 31, 23, 30), Time.utc(2026, 11, 1, 0, 0), Time.utc(2026, 11, 15, 10, 0), Time.utc(2026, 12, 1, 0, 0) ]
        .map { |starts_at| session_on(party, starts_at: starts_at) }
    end

    before { sign_in_as(account) }

    it "the read of \"2026-11\" returns exactly the sessions of 01/11 00:00 and 15/11 (past days of the month included)" do
      read_month("2026-11")

      expect(response).to have_http_status(:ok)
      expect(session_ids).to match_array([ sessions[1].id, sessions[2].id ])
    end

    [ "2026-13", "abc", "" ].each do |invalid|
      it "refuses the invalid month #{invalid.inspect} with a client error (4xx), never a 500" do
        read_month("2026-11")
        expect(response).to have_http_status(:ok)

        read_month(invalid)

        expect(response.status).to be_between(400, 499)
        expect(response.body).not_to include("starts_at")
      end
    end
  end

  describe "criterion 6: no query per session nor per member" do
    def table_with_answered_players(account, role)
      party = role == :gm ? party_led_by(account) : party_led_by.tap { |led| join_as_player(led, account) }
      answering = party.party_memberships.where(role: role_key(:player)).to_a
      answering += Array.new(4 - answering.size) { join_as_player(party) }
      yield party, answering
    end

    def add_answered_sessions(party, answering, count)
      count.times do |index|
        game_session = session_on(party, starts_at: Time.utc(2026, 11, 25 + index, 18))
        answering.each_with_index { |membership, rank| answer(game_session, membership, %i[present maybe absent present][rank]) }
      end
    end

    def measured_read(account)
      switch_to(account)
      read_upcoming
      count_sql_queries { read_upcoming }
    end

    it "the number of SQL queries is the same for 5 parties x 3 sessions x 4 answers as for 1 party with 1 session" do
      small = create(:user)
      table_with_answered_players(small, :player) { |party, answering| add_answered_sessions(party, answering, 1) }
      large = create(:user)
      %i[gm gm player player player].each do |role|
        table_with_answered_players(large, role) { |party, answering| add_answered_sessions(party, answering, 3) }
      end

      small_count = measured_read(small)
      large_count = measured_read(large)

      expect(response).to have_http_status(:ok)
      expect(sessions_json.size).to eq(15)
      expect(large_count).to eq(small_count)
    end
  end
end
