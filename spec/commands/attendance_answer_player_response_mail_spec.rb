require "rails_helper"

# Acceptance (e-mail to the game master when a player answers), at the common
# write point AttendanceAnswer.record: criteria 1 (nothing written, nothing
# sent), 2 (category off), 5 (own answer of the game master, other table).
RSpec.describe "AttendanceAnswer.record: e-mail to the game master" do
  include AttendanceResponseHelpers
  include PlayerResponseMailHelpers

  around { |example| travel_to(now) { example.run } }

  let!(:table) { table_with_session(players: 1) }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:player) { table[3][0] }
  let(:gm_membership) { PartyMembership.find_by!(party: table[0], user: gm) }

  before { ActionMailer::Base.deliveries.clear }

  describe "criterion 1: no e-mail when nothing is created or changed" do
    before do
      record_answer(game_session, player, status_key(:present))
      perform_enqueued_jobs
      ActionMailer::Base.deliveries.clear
      clear_enqueued_jobs
    end

    it "queues nothing when J1 sends the same \"présent\" status a second time, and changes no answer" do
      expect { record_answer(game_session, player, status_key(:present)) }.not_to(change { attendance_rows })

      expect(mail_jobs).to be_empty
      expect(delivered_to(gm)).to be_empty
    end

    it "queues nothing for an invalid status, and changes no answer" do
      expect do
        record_answer(game_session, player, "unlisted")
      rescue ActiveRecord::RecordInvalid, ArgumentError
        nil
      end.not_to(change { attendance_rows })

      expect(mail_jobs).to be_empty
      expect(delivered_to(gm)).to be_empty
    end

    it "queues nothing when J1 answers after the start of S, and changes no answer" do
      expect { record_answer(game_session, player, status_key(:absent), now: starts_at + 1.minute) }
        .not_to(change { attendance_rows })

      expect(mail_jobs).to be_empty
      expect(delivered_to(gm)).to be_empty
    end

    it "queues nothing when the write is rolled back by a failing transaction, and changes no answer" do
      expect do
        ActiveRecord::Base.transaction do
          record_answer(game_session, player, status_key(:absent))
          raise ActiveRecord::Rollback
        end
      end.not_to(change { attendance_rows })

      expect(mail_jobs).to be_empty
      expect(delivered_to(gm)).to be_empty
    end

    it "queues nothing for a new answer rolled back by a failing transaction" do
      newcomer = new_player(table[0])
      ActiveRecord::Base.transaction do
        record_answer(game_session, newcomer, status_key(:present))
        raise ActiveRecord::Rollback
      end

      expect(status_of(game_session, newcomer)).to be_nil
      expect(mail_jobs).to be_empty
      expect(delivered_to(gm)).to be_empty
    end
  end

  describe "an answer actually recorded (control of criteria 1, 2 and 5)" do
    it "queues one e-mail for a new answer, one for a changed answer, delivered only by the job" do
      record_answer(game_session, player, status_key(:present))
      record_answer(game_session, player, status_key(:absent))

      expect(mail_jobs.size).to eq(2)
      expect(deliveries).to be_empty
      expect(delivered_to(gm).size).to eq(2)
    end

    it "carries identifiers only in the job: no serialized record, no e-mail address" do
      record_answer(game_session, player, status_key(:maybe))

      serialized = mail_jobs.map { |job| job.fetch("arguments") }.to_json
      expect(mail_jobs.size).to eq(1)
      expect(serialized).not_to include("_aj_globalid")
      expect(serialized).not_to include(gm.email, player.user.email)
    end
  end

  describe "criterion 2: category \"réponse d'un joueur\" off" do
    before { disable_category(gm, :player_response) }

    it "records the answer and sends nothing to the game master" do
      record_answer(game_session, player, status_key(:maybe))

      expect(status_of(game_session, player)).to eq(status_key(:maybe))
      expect(delivered_to(gm)).to be_empty
    end
  end

  describe "criterion 2: the other categories do not govern this e-mail" do
    before do
      disable_category(gm, :sessions)
      disable_category(gm, :reminder_24h)
      disable_category(gm, :invitation)
    end

    it "still e-mails the game master who only turned off the other categories" do
      record_answer(game_session, player, status_key(:present))

      expect(delivered_to(gm).size).to eq(1)
    end
  end

  describe "criterion 5: own answer of the game master, and another table" do
    it "sends no \"réponse d'un joueur\" e-mail when the game master records his own answer" do
      record_answer(game_session, gm_membership, status_key(:present))
      record_answer(game_session, gm_membership, status_key(:absent))

      expect(status_of(game_session, gm_membership)).to eq(status_key(:absent))
      expect(delivered_to(gm)).to be_empty
    end

    it "e-mails only the game master of Q when a player of Q answers a session of Q" do
      other_party, other_gm, other_session, other_players = table_with_session(players: 1)
      record_answer(other_session, other_players.first, status_key(:present))

      expect(other_party).not_to eq(table[0])
      expect(delivered_to(gm)).to be_empty
      expect(mails_to(other_gm).size).to eq(1)
      expect(deliveries.flat_map(&:to)).to eq([ other_gm.email ])
    end
  end
end
