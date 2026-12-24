require "rails_helper"

# Parameters of the wrong shape are refused with a 422 and write nothing.
RSpec.describe "Attendance answer: malformed parameters", type: :request do
  include AccountsHelpers
  include GmAttendanceHelpers

  around { |example| travel_to(now) { with_forgery_protection { example.run } } }

  let!(:table) { table_with_session(players: 2) }
  let(:game_session) { table[2] }
  let(:gm) { table[1] }
  let(:player) { table[3][0] }
  let(:fellow) { table[3][1] }

  def put_json(params)
    put attendance_path(game_session), params: params, as: :json,
                                       headers: { "X-CSRF-Token" => session_csrf_token }
  end

  def expect_refusal
    expect(response).to have_http_status(:unprocessable_content)
    expect(GameSessionAttendance.count).to eq(0)
  end

  before { sign_in_as(player.user) }

  { "a string" => "present", "a number" => 1, "an array" => [ { status: "present" } ],
    "a boolean" => true }.each do |shape, value|
    it "refuses `attendance` sent as #{shape}" do
      put_json(attendance: value)

      expect_refusal
    end
  end

  it "refuses `attendance` sent as a form string" do
    put_attendance(game_session, { attendance: "present" }, token: session_csrf_token)

    expect_refusal
  end

  { "an array" => [ 1 ], "an object" => { id: 1 }, "a boolean" => true }.each do |shape, value|
    it "refuses a membership id sent as #{shape} at the top level" do
      put_json(party_membership_id: value, attendance: { status: "present" })

      expect_refusal
    end

    it "refuses a membership id sent as #{shape} under `attendance`" do
      put_json(attendance: { status: "present", party_membership_id: value })

      expect_refusal
    end
  end

  it "still records only the sender's answer when he names another player" do
    put_json(attendance: { status: "maybe", party_membership_id: fellow.id })

    expect(response).to have_http_status(:ok)
    expect(GameSessionAttendance.pluck(:party_membership_id, :status)).to eq([ [ player.id, "maybe" ] ])
  end

  it "still refuses a player naming the game master" do
    put_json(party_membership_id: gm_membership_of(table[0]).id, attendance: { status: "present" })

    expect_refusal
  end
end
