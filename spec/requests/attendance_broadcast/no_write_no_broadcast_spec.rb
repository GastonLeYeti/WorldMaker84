require "rails_helper"

# Acceptance, criterion 4: nothing is broadcast when nothing was written
# (started session, invalid status, stranger, refused request, rolled back
# transaction). Contract at the top of spec/support/attendance_broadcast_helpers.rb.
RSpec.describe "Attendance broadcast: nothing broadcast without a write", :attendance_broadcast, type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  before do
    travel_to now
    pubsub.clear
  end

  after { travel_back }

  let!(:table) { table_with_session(players: 2) }
  let(:party) { table[0] }
  let(:game_session) { table[2] }
  let(:j1_membership) { table[3][0] }
  let(:j1) { j1_membership.user }

  def expect_nothing_written_nor_broadcast
    rows_before = attendance_rows
    yield
    expect(attendance_rows).to eq(rows_before)
    expect(all_attendance_broadcasts).to be_empty
  end

  describe "criterion 4: a started session, an invalid status, a stranger (404) and a rolled back write " \
           "broadcast nothing and create or change no answer" do
    it "an answer to a session that has already started" do
      started = new_game_session(party: party, author: table[1], starts_at: now - 1.hour)
      sign_in_as(j1)

      expect_nothing_written_nor_broadcast { answer(started, status_key(:present)) }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "an answer to a session that has already started, recorded directly at the common writing point" do
      started = new_game_session(party: party, author: table[1], starts_at: now - 1.hour)

      expect_nothing_written_nor_broadcast do
        AttendanceAnswer.record(game_session: started, party_membership: j1_membership, status: status_key(:present))
      end
    end

    [ "unlisted", "", "PRESENT" ].each do |status|
      it "an invalid status #{status.inspect} on an upcoming session" do
        sign_in_as(j1)

        expect_nothing_written_nor_broadcast { answer(game_session, status) }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "an account foreign to the table gets a 404" do
      sign_in_as(create(:user))

      expect_nothing_written_nor_broadcast { answer(game_session, status_key(:present)) }
      expect(response).to have_http_status(:not_found)
    end

    it "a player of another table forging the session of P1 under his own party gets a 404" do
      other_party, = table_with_session(players: 0)
      other_player = new_player(other_party).user
      sign_in_as(other_player)

      expect_nothing_written_nor_broadcast { answer(game_session, status_key(:present), party: other_party) }
      expect(response).to have_http_status(:not_found)
    end

    it "a request without CSRF token is refused" do
      with_forgery_protection do
        sign_in_as(j1)

        expect_nothing_written_nor_broadcast { answer(game_session, status_key(:present), token: nil) }
      end
      expect(response).not_to be_successful
    end

    it "an answer whose enclosing transaction is rolled back" do
      expect_nothing_written_nor_broadcast do
        ActiveRecord::Base.transaction(requires_new: true) do
          AttendanceAnswer.record(game_session: game_session, party_membership: j1_membership, status: status_key(:maybe))
          raise ActiveRecord::Rollback
        end
      end
    end

    it "an answer whose enclosing transaction fails with an error" do
      expect_nothing_written_nor_broadcast do
        ActiveRecord::Base.transaction(requires_new: true) do
          AttendanceAnswer.record(game_session: game_session, party_membership: j1_membership, status: status_key(:maybe))
          raise ActiveRecord::StatementInvalid, "simulated failure after the write"
        end
      rescue ActiveRecord::StatementInvalid
        nil
      end
    end

    it "control: a valid answer to the upcoming session does broadcast once (the refusals above are meaningful)" do
      sign_in_as(j1)

      answer(game_session, status_key(:present))

      expect(response).to be_successful
      expect(all_attendance_broadcasts.size).to eq(1)
    end
  end
end
