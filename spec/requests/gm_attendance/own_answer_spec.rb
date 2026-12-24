require "rails_helper"

# Acceptance, criteria 3, 4 and 5: the game master records his own answer like
# a player. It never touches the session, queues no e-mail, keeps a single
# answer per session and is closed once the session has started. Contract:
# spec/support/gm_attendance_helpers.rb.
RSpec.describe "Attendance answer of the game master: recording", type: :request do
  include AccountsHelpers
  include GmAttendanceHelpers

  around { |example| travel_to(now) { with_forgery_protection { example.run } } }

  let!(:table) { table_with_session(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:players) { table[3] }
  let(:gm_membership) { gm_membership_of(party) }

  describe "criterion 3: absent on an upcoming session" do
    before { record_answer(game_session, players[0], "present") }

    %w[absent maybe].each do |status|
      it "records \"#{status}\" without deleting nor changing the session, and queues no e-mail" do
        sign_in_as(gm)
        attributes = game_session.reload.attributes
        clear_enqueued_jobs

        answer(game_session, status)

        expect(response).to have_http_status(:success)
        expect(response.parsed_body).to eq({ "status" => status })
        expect(status_of(game_session, gm_membership)).to eq(status)
        expect(GameSession.find(game_session.id).attributes).to eq(attributes)
        expect(status_of(game_session, players[0])).to eq("present")
        expect(mail_jobs).to be_empty
      end
    end

    it "is read \"absent\" by a player, with one present less in the counts and no e-mail address" do
      sign_in_as(players[0].user)
      before_counts = planning_entry(game_session).fetch("counts")
      switch_to(gm)
      answer(game_session, "absent")
      expect_no_email_address_of(gm, *players.map(&:user))
      switch_to(players[0].user)
      entry = planning_entry(game_session)

      expect(before_counts).to eq({ "present" => 2, "maybe" => 0, "absent" => 0, "no_response" => 1 })
      expect(entry.fetch("counts")).to eq({ "present" => 1, "maybe" => 0, "absent" => 1, "no_response" => 1 })
      expect(entry.fetch("members")).to include({ "pseudo" => gm.pseudo, "readable_id" => gm.readable_id, "status" => "absent" })
      expect_no_email_address_of(gm, *players.map(&:user))
    end

    it "leaves the session open to the answers of the players" do
      sign_in_as(gm)
      answer(game_session, "absent")
      switch_to(players[1].user)
      answer(game_session, "present")

      expect(response).to have_http_status(:success)
      expect(status_of(game_session, players[1])).to eq("present")
    end
  end

  describe "criterion 4: a single answer, the last one" do
    it "keeps one record through absent, maybe then present, and reads the last value each time" do
      sign_in_as(gm)

      %w[absent maybe present].each do |status|
        answer(game_session, status)

        expect(response).to have_http_status(:success)
        expect(attendance_rows).to eq([ [ game_session.id, gm_membership.id, status ] ])
        expect(own_answer_body(game_session)).to eq({ "status" => status })
      end
    end
  end

  describe "criterion 5: session already started" do
    { "an hour ago" => 1.hour, "right now" => 0.seconds }.each do |label, elapsed|
      context "when it started #{label}" do
        before do
          game_session.update_columns(starts_at: now - elapsed)
          sign_in_as(gm)
        end

        it "refuses a first answer and creates none" do
          answer(game_session, "absent")

          expect_client_error
          expect(attendance_rows).to be_empty
        end

        it "refuses the change of a recorded answer and keeps it" do
          record_answer(game_session, gm_membership, "maybe")
          answer(game_session, "absent")

          expect_client_error
          expect(attendance_rows).to eq([ [ game_session.id, gm_membership.id, "maybe" ] ])
        end
      end
    end
  end
end
