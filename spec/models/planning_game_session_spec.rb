require "rails_helper"

# Acceptance (ticket "Modèle de données du planning"): the session (séance) and
# the attendance answers. Contract: spec/support/planning_helpers.rb.
RSpec.describe "Planning: game sessions and attendances" do
  include PlanningHelpers

  let(:party_and_gm) { create_gm_party }
  let(:party) { party_and_gm.first }
  let(:gm) { party_and_gm.last }

  describe "a second answer for the same session and member" do
    let(:game_session) { create_session(party: party, author: gm) }
    let(:member) { add_player(party) }

    before { GameSessionAttendance.create!(game_session: game_session, party_membership: member, status: status_key(:present)) }

    it "is refused by the model and the existing answer is unchanged" do
      expect(refused_by_model? { GameSessionAttendance.create(game_session: game_session, party_membership: member, status: status_key(:absent)) }).to be(true)
      expect(GameSessionAttendance.find_by!(game_session: game_session, party_membership: member).status).to eq(status_key(:present))
    end

    it "is refused by the database (unique constraint) and the existing answer is unchanged" do
      expect { insert_attendance_sql(game_session: game_session, membership: member, status: stored(GameSessionAttendance, :status, status_key(:absent))) }
        .to raise_error(ActiveRecord::RecordNotUnique)
      expect(GameSessionAttendance.where(game_session: game_session, party_membership: member).pluck(:status)).to eq([ status_key(:present) ])
    end
  end

  describe "who may be attached to a session" do
    it "refuses an answer of a member of another party" do
      game_session = create_session(party: party, author: gm)
      other_party = create(:party)
      outsider = create(:party_membership, :player, party: other_party)

      expect(refused_by_model? { GameSessionAttendance.create(game_session: game_session, party_membership: outsider, status: status_key(:present)) }).to be(true)
    end

    it "refuses a session authored by a simple player of the party" do
      player = add_player(party).user

      expect(refused_by_model? { create_session(party: party, author: player) }).to be(true)
    end

    it "refuses a session authored by someone with no membership in the party" do
      expect(refused_by_model? { create_session(party: party, author: create(:user)) }).to be(true)
    end

    it "accepts a session authored by the game master" do
      expect(create_session(party: party, author: gm)).to be_persisted
    end

    it "does not depend on the generation status of the party" do
      statuses = Party.respond_to?(:statuses) ? Party.statuses.keys : [ nil ]
      statuses.each do |status|
        other = create(:party, **(status ? { status: status } : {}))
        author = create(:user)
        create(:party_membership, :game_master, party: other, user: author)

        expect(create_session(party: other, author: author)).to be_persisted
      end
    end
  end

  describe "the closed lists (location, answer status, free text)" do
    it "refuses a location outside online / at the GM's / other, in the model and in the database" do
      expect(refused_by_model? { build_session(party: party, author: gm, location: "castle").tap(&:save!) }).to be(true)
      expect { insert_session_sql(party: party, author: gm, location: stored_out_of_list(GameSession, :location)) }
        .to raise_error(ActiveRecord::StatementInvalid)
    end

    it "refuses an answer status outside present / maybe / absent, in the model and in the database" do
      game_session = create_session(party: party, author: gm)
      member = add_player(party)

      expect(refused_by_model? { GameSessionAttendance.create!(game_session: game_session, party_membership: member, status: "late") }).to be(true)
      expect { insert_attendance_sql(game_session: game_session, membership: member, status: stored_out_of_list(GameSessionAttendance, :status)) }
        .to raise_error(ActiveRecord::StatementInvalid)
    end

    it "refuses the location 'other' without free text, in the model and in the database" do
      other = location_key(:other)

      expect(refused_by_model? { build_session(party: party, author: gm, location: other, location_details: nil).tap(&:save!) }).to be(true)
      expect(refused_by_model? { build_session(party: party, author: gm, location: other, location_details: "").tap(&:save!) }).to be(true)
      expect { insert_session_sql(party: party, author: gm, location: stored(GameSession, :location, other), location_details: nil) }
        .to raise_error(ActiveRecord::StatementInvalid)
    end

    it "refuses free text with 'online' or 'at the GM's', in the model and in the database" do
      [ :online, :gm_home ].each do |name|
        key = location_key(name)

        expect(refused_by_model? { build_session(party: party, author: gm, location: key, location_details: "Somewhere").tap(&:save!) }).to be(true)
        expect { insert_session_sql(party: party, author: gm, location: stored(GameSession, :location, key), location_details: "Somewhere") }
          .to raise_error(ActiveRecord::StatementInvalid)
      end
    end

    it "accepts 'other' with free text (control for the database refusals above)" do
      expect { insert_session_sql(party: party, author: gm, location: stored(GameSession, :location, location_key(:other)), location_details: "Café du coin") }
        .not_to raise_error
      expect(create_session(party: party, author: gm, location: location_key(:other), location_details: "Café du coin")).to be_persisted
    end
  end

  describe "no answer means 'sans réponse' (the fourth state, never 'absent')" do
    let(:game_session) { create_session(party: party, author: gm) }
    let!(:members) { Array.new(3) { add_player(party) } }

    before { GameSessionAttendance.create!(game_session: game_session, party_membership: members.first, status: status_key(:absent)) }

    it "reads 'absent' for the member who answered and 'sans réponse' for the two others" do
      expect(game_session.response_status_of(members.first)).to eq(status_key(:absent))
      expect(game_session.response_status_of(members[1])).to be_nil
      expect(game_session.response_status_of(members[2])).to be_nil
    end

    it "creates no record for the members who did not answer, even when reading their state" do
      members.each { |member| game_session.response_status_of(member) }

      expect(GameSessionAttendance.where(game_session: game_session).count).to eq(1)
    end

    it "never confuses 'sans réponse' with 'absent'" do
      expect(game_session.response_status_of(members[1])).not_to eq(game_session.response_status_of(members.first))
    end

    it "does not raise when a session has no answer at all" do
      empty = create_session(party: party, author: gm)

      expect { members.each { |member| empty.response_status_of(member) } }.not_to raise_error
    end
  end

  describe "dates in UTC and deletion with the answers" do
    it "stores a start of 03/10/2026 20:00 Paris time as 18:00 UTC" do
      game_session = Time.use_zone("Europe/Paris") do
        create_session(party: party, author: gm, starts_at: Time.zone.local(2026, 10, 3, 20, 0))
      end

      stored_utc = ActiveRecord::Base.connection.select_value(
        "SELECT to_char(starts_at, 'YYYY-MM-DD HH24:MI') FROM #{GameSession.table_name} WHERE id = #{game_session.id}"
      )
      expect(game_session.reload.starts_at.utc.strftime("%H:%M")).to eq("18:00")
      expect(stored_utc).to eq("2026-10-03 18:00")
    end

    it "deletes the answers of a deleted session and only those" do
      doomed = create_session(party: party, author: gm)
      kept = create_session(party: party, author: gm)
      member = add_player(party)
      GameSessionAttendance.create!(game_session: doomed, party_membership: member, status: status_key(:present))
      GameSessionAttendance.create!(game_session: kept, party_membership: member, status: status_key(:maybe))

      doomed.destroy!

      expect(GameSessionAttendance.where(game_session_id: doomed.id)).to be_empty
      expect(GameSessionAttendance.where(game_session_id: kept.id).count).to eq(1)
    end
  end

  describe "factories" do
    it "builds a persisted session, an answer and a preference" do
      expect(create(:game_session)).to be_persisted
      expect(create(:game_session_attendance)).to be_persisted
      expect(create(:notification_preference)).to be_persisted
    end
  end
end
