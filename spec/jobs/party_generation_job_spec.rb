require "rails_helper"

# Acceptance (ticket "Lancement asynchrone de la génération d'une partie").
# The contract (names fixed by the acceptance specs) is described at the top of
# spec/support/party_generation_job_helpers.rb.
#
# Not automatable here: the real generation content (deferred, no provider);
# the fact that the Solid Queue worker runs the job outside the web process
# (verified by the request spec that nothing runs in the request cycle, and by
# the review of config/queue.yml).
RSpec.describe "Asynchronous party generation job", type: :party_generation_job do
  let(:party) { build_generating_table }

  before { party }

  describe "success (criterion: « prête » and the event reaches the game master only)" do
    before { allow(PartyGeneration).to receive(:generate).with(party) }

    it "sets the status of the party to ready" do
      run_job(party.id)

      expect(status_of(party)).to eq(Party.statuses.fetch("ready"))
    end

    it "broadcasts one success event on the personal channel of the game master" do
      expect { run_job(party.id) }
        .to have_broadcasted_to(game_master).from_channel(PartyGenerationChannel)
        .with(a_hash_including("event" => PartyGenerationJobHelpers::READY_EVENT, "party_id" => party.id))
        .exactly(:once)
    end

    it "broadcasts nothing to a player of the party" do
      expect { run_job(party.id) }.not_to have_broadcasted_to(player).from_channel(PartyGenerationChannel)
    end

    it "broadcasts nothing to an account that does not belong to the party" do
      expect { run_job(party.id) }.not_to have_broadcasted_to(stranger).from_channel(PartyGenerationChannel)
    end

    it "does not broadcast to the game master of another party" do
      other_party = create(:party, :generating)
      other_gm = create(:user).tap { |user| create(:party_membership, :game_master, party: other_party, user: user) }

      expect { run_job(party.id) }.not_to have_broadcasted_to(other_gm).from_channel(PartyGenerationChannel)
    end

    it "never puts an e-mail address in the event" do
      run_job(party.id)

      expect(broadcasts_to(game_master).join).not_to match(/@/)
    end

    it "leaves the other parties untouched" do
      other_party = create(:party, :generating)

      run_job(party.id)

      expect(status_of(other_party)).to eq(Party.statuses.fetch("generating"))
    end
  end

  describe "failure (criterion: never left « en génération »)" do
    [ RuntimeError, ArgumentError, NoMethodError, Timeout::Error ].each do |error|
      context "when the generation raises #{error}" do
        before { allow(PartyGeneration).to receive(:generate).and_raise(error, "generation went wrong") }

        it "does not let the error escape the job" do
          expect { run_job(party.id) }.not_to raise_error
        end

        it "sets the status of the party to failed, never leaving it generating" do
          run_job(party.id)

          expect(status_of(party)).to eq(Party.statuses.fetch("failed"))
        end

        it "broadcasts one failure event on the personal channel of the game master only" do
          expect { run_job(party.id) }
            .to have_broadcasted_to(game_master).from_channel(PartyGenerationChannel)
            .with(a_hash_including("event" => PartyGenerationJobHelpers::FAILED_EVENT, "party_id" => party.id))
            .exactly(:once)
          expect(broadcasts_to(player)).to be_empty
          expect(broadcasts_to(stranger)).to be_empty
        end

        it "does not enqueue a retry of the job" do
          expect { run_job(party.id) }.not_to have_enqueued_job(PartyGenerationJob)
        end
      end
    end
  end

  describe "party cancelled before the job runs (criterion: no error, nothing created, no notification)" do
    before do
      allow(PartyGeneration).to receive(:generate)
      cancel_party(party)
    end

    it "ends without an unhandled error" do
      expect { run_job(party.id) }.not_to raise_error
    end

    it "runs no generation and creates no party nor any related row" do
      counts = row_counts

      run_job(party.id)

      expect(PartyGeneration).not_to have_received(:generate)
      expect(row_counts).to eq(counts)
      expect(Party.where(id: party.id)).to be_empty
    end

    it "broadcasts nothing, to anybody" do
      expect { run_job(party.id) }.not_to have_broadcasted_to(game_master).from_channel(PartyGenerationChannel)
      expect(broadcasts_to(game_master)).to be_empty
    end
  end

  describe "party cancelled while the generation runs (criterion: guard before every write)" do
    before do
      allow(PartyGeneration).to receive(:generate) { |generated| cancel_party(generated) }
    end

    it "ends without an unhandled error and does not bring the party back" do
      expect { run_job(party.id) }.not_to raise_error

      expect(Party.where(id: party.id)).to be_empty
    end

    it "broadcasts nothing after the cancellation" do
      run_job(party.id)

      expect(broadcasts_to(game_master)).to be_empty
    end

    it "also ends quietly when the generation fails after the cancellation" do
      allow(PartyGeneration).to receive(:generate) do |generated|
        cancel_party(generated)
        raise "provider down"
      end

      expect { run_job(party.id) }.not_to raise_error
      expect(Party.where(id: party.id)).to be_empty
      expect(broadcasts_to(game_master)).to be_empty
    end
  end

  describe "party already settled while the generation runs (criterion: still « en génération » before writing)" do
    it "does not overwrite a status fixed by someone else during the run, and does not broadcast" do
      allow(PartyGeneration).to receive(:generate) do |generated|
        Party.where(id: generated.id).update_all(status: Party.statuses.fetch("failed"))
      end

      run_job(party.id)

      expect(status_of(party)).to eq(Party.statuses.fetch("failed"))
      expect(broadcasts_to(game_master)).to be_empty
    end
  end

  describe "party already « prête » or « échec » (criterion: duplicate or re-run has no effect)" do
    %w[ready failed].each do |settled|
      context "when the party is #{settled}" do
        before do
          Party.where(id: party.id).update_all(status: Party.statuses.fetch(settled))
          allow(PartyGeneration).to receive(:generate)
        end

        it "neither runs the generation nor changes the status or the party at all" do
          before_updated_at = stored_updated_at(party)
          counts = row_counts

          run_job(party.id)

          expect(PartyGeneration).not_to have_received(:generate)
          expect(status_of(party)).to eq(Party.statuses.fetch(settled))
          expect(stored_updated_at(party)).to eq(before_updated_at)
          expect(row_counts).to eq(counts)
        end

        it "broadcasts nothing" do
          run_job(party.id)

          expect(broadcasts_to(game_master)).to be_empty
        end
      end
    end

    it "runs the generation and notifies once even when the job is performed twice" do
      allow(PartyGeneration).to receive(:generate)

      2.times { run_job(party.id) }

      expect(PartyGeneration).to have_received(:generate).once
      expect(decoded_broadcasts_to(game_master).size).to eq(1)
    end
  end

  describe "an unknown or malformed identifier" do
    it "ends without an unhandled error and broadcasts nothing" do
      allow(PartyGeneration).to receive(:generate)

      [ 0, 987_654_321, nil, "abc" ].each do |bad_id|
        expect { run_job(bad_id) }.not_to raise_error
      end
      expect(PartyGeneration).not_to have_received(:generate)
    end
  end
end
