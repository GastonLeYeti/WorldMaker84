require "rails_helper"

# Two real database connections deleting the same session. No test transaction:
# each thread must see the committed rows, which are removed by hand afterwards.
RSpec.describe GameSessionPlanning, ".remove (parallel calls)" do
  include ActiveJob::TestHelper

  self.use_transactional_tests = false

  let(:now) { Time.utc(2026, 10, 20, 12, 0) }
  let!(:party) { create(:party) }
  let!(:gm) { create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) } }
  let!(:players) { create_list(:party_membership, 2, :player, party: party) }
  let!(:game_session) do
    GameSession.create!(party: party, author: gm, starts_at: now + 10.days, duration_minutes: 120,
                        location: "online")
  end

  after do
    universe = party.universe
    accounts = [ gm, universe.owner, *players.map(&:user) ]
    GameSession.where(party_id: party.id).delete_all
    PartyMembership.where(party_id: party.id).delete_all
    party.delete
    universe.delete
    User.where(id: accounts.map(&:id)).delete_all
  end

  # Both threads load the session before either of them deletes it.
  def remove_in_parallel(copies)
    barrier = Concurrent::CyclicBarrier.new(copies)
    Array.new(copies) do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          copy = GameSession.find(game_session.id)
          barrier.wait
          described_class.remove(game_session: copy, now: now)
          :deleted
        rescue ActiveRecord::RecordNotFound
          :already_gone
        end
      end
    end.map(&:value)
  end

  it "cancels the session once" do
    outcomes = remove_in_parallel(2)

    expect(outcomes).to contain_exactly(:deleted, :already_gone)
    expect(enqueued_jobs.count { |job| job["job_class"] == "ActionMailer::MailDeliveryJob" }).to eq(2)
  end
end
