require "rails_helper"

# Acceptance, criterion 1: nobody but the game master answers for the game
# master, even with a forged request. Contract:
# spec/support/gm_attendance_helpers.rb.
RSpec.describe "Attendance answer of the game master: forged requests", type: :request do
  include AccountsHelpers
  include GmAttendanceHelpers

  around { |example| travel_to(now) { with_forgery_protection { example.run } } }

  let!(:table) { table_with_session(players: 1) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:player) { table[3][0] }
  let(:gm_membership) { gm_membership_of(party) }
  let!(:other_table) { table_with_session(players: 1) }

  before { record_answer(game_session, gm_membership, "maybe") }

  GmAttendanceHelpers::FORGED_PARAMETERS.each do |place, forged|
    context "with the membership of the game master #{place}" do
      let(:params) { forged.call(gm_membership.id) }

      it "leaves the answer of the game master unchanged when a player of the party sends it" do
        sign_in_as(player.user)
        put_attendance(game_session, params, token: session_csrf_token)

        expect(status_of(game_session, gm_membership)).to eq("maybe")
      end

      it "refuses the request of a player of the party and records nothing, not even for himself" do
        sign_in_as(player.user)
        rows = attendance_rows
        put_attendance(game_session, params, token: session_csrf_token)

        expect_client_error
        expect(attendance_rows).to eq(rows)
      end

      it "creates no answer of the game master when he has none and a player sends it" do
        GameSessionAttendance.delete_all
        sign_in_as(player.user)
        put_attendance(game_session, params, token: session_csrf_token)

        expect(status_of(game_session, gm_membership)).to be_nil
      end

      it "answers 404 to a stranger, a player and a game master of another table, and records nothing" do
        rows = attendance_rows

        [ create(:user), other_table[3][0].user, other_table[1] ].each do |account|
          switch_to(account)
          put_attendance(game_session, params, token: session_csrf_token)

          expect(response).to have_http_status(:not_found)
          expect(attendance_rows).to eq(rows)
        end
      end

      it "sends the anonymous visitor to the sign-in page and records nothing" do
        rows = attendance_rows
        get "/users/sign_in"
        token = response.body[/name="csrf-token" content="([^"]+)"/, 1]
        put_attendance(game_session, params, token: token, headers: { "ACCEPT" => "text/html" })

        expect(response).to redirect_to("/users/sign_in")
        expect(attendance_rows).to eq(rows)
      end
    end
  end

  it "never lets the game master answer for a player" do
    record_answer(game_session, player, "present")
    sign_in_as(gm)

    GmAttendanceHelpers::FORGED_PARAMETERS.each_value do |forged|
      put_attendance(game_session, forged.call(player.id), token: session_csrf_token)
      expect(status_of(game_session, player)).to eq("present")
    end
  end

  it "refuses the answer of the game master without CSRF token" do
    sign_in_as(gm)
    answer(game_session, "absent", token: nil)

    expect_client_error
    expect(status_of(game_session, gm_membership)).to eq("maybe")
  end
end
