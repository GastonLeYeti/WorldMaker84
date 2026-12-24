require "rails_helper"

# Acceptance, criterion 6: changing the date or the hour of a session resets
# every answer; the player is back to "sans réponse" and the game master to
# "présent" by default. Contract: spec/support/gm_attendance_helpers.rb.
RSpec.describe "Attendance answer of the game master: session moved", type: :request do
  include AccountsHelpers
  include GmAttendanceHelpers

  around { |example| travel_to(now) { with_forgery_protection { example.run } } }

  let!(:table) { table_with_session(players: 1) }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:player) { table[3][0] }
  let(:gm_membership) { gm_membership_of(table[0]) }

  before do
    record_answer(game_session, gm_membership, "absent")
    record_answer(game_session, player, "present")
    sign_in_as(gm)
  end

  { "date" => "2026-11-14T18:00:00Z", "hour" => "2026-11-07T20:00:00Z" }.each do |change, starts_at|
    context "when only the #{change} changes" do
      before { patch_session(game_session, starts_at: starts_at) }

      it "is read by the player as himself \"sans réponse\" and the game master \"présent\"" do
        switch_to(player.user)
        entry = planning_entry(game_session)

        expect(entry.fetch("starts_at")).to eq(starts_at)
        expect(entry.fetch("own_status")).to be_nil
        expect(status_in(entry, player.user)).to be_nil
        expect(status_in(entry, gm)).to eq("present")
        expect(entry.fetch("counts")).to eq({ "present" => 1, "maybe" => 0, "absent" => 0, "no_response" => 1 })
      end

      it "gives \"present\" to the game master who reads his own answer" do
        expect(own_answer_body(game_session)).to eq({ "status" => "present" })
      end
    end
  end

  it "keeps the game master \"absent\" when neither the date nor the hour changes" do
    patch_session(game_session, message: "Apportez des dés")

    expect(status_in(planning_entry(game_session), gm)).to eq("absent")
    expect(status_of(game_session, player)).to eq("present")
  end
end
