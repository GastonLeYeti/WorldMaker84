require "rails_helper"

# An e-mail answer link followed while the game master cancels or reschedules
# the session, on two real database connections and in both arrival orders. The
# first one is paused while it holds its locks; it resumes only once the second
# one is seen waiting for them. No test transaction: each thread must see the
# committed rows, which are removed by hand afterwards.
RSpec.describe GameSessionPlanning, "against an e-mail answer link" do
  include ActiveJob::TestHelper

  self.use_transactional_tests = false

  let(:now) { Time.current.change(usec: 0) }
  let!(:party) { create(:party) }
  let!(:gm) { create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) } }
  let!(:player) { create(:party_membership, :player, party: party) }
  let!(:game_session) do
    GameSession.create!(party: party, author: gm, starts_at: now + 10.days, duration_minutes: 120,
                        location: "online")
  end
  let!(:secret) do
    GameSessionResponseToken.issue(game_session: game_session, party_membership: player, status: "present")
  end

  after do
    universe = party.universe
    accounts = [ gm, universe.owner, player.user ]
    PartyOwnedRecords.delete_for(party)
    party.delete
    universe.delete
    User.where(id: accounts.map(&:id)).delete_all
  end

  def follow_link = GameSessionResponseToken.redeem(secret, now)

  def cancel = described_class.remove(game_session: GameSession.find(game_session.id), now: now) && :cancelled

  def reschedule
    described_class.change(game_session: GameSession.find(game_session.id),
                           attributes: { starts_at: now + 12.days }, now: now)
    :rescheduled
  end

  # Holds the first caller of +receiver+.+method+ until the returned +resume+
  # queue is fed; +reached+ is fed once it is held.
  def pause_at(receiver, method)
    reached = Queue.new
    resume = Queue.new
    allow(receiver).to receive(method).and_wrap_original do |original, *args, **options, &block|
      reached << true
      resume.pop(timeout: 10)
      original.call(*args, **options, &block)
    end
    [ reached, resume ]
  end

  # Runs +action+ on its own connection; returns its thread and backend pid.
  def on_own_connection(action)
    backend = Queue.new
    thread = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        backend << connection.select_value("SELECT pg_backend_pid()")
        action.call
      end
    rescue ActiveRecord::ActiveRecordError => error
      error.class
    end
    [ thread, backend.pop(timeout: 10) ]
  end

  def wait_until_blocked(thread, pid)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 10
    sql = "SELECT cardinality(pg_blocking_pids(#{pid.to_i})) > 0"
    until ActiveRecord::Base.connection.uncached { ActiveRecord::Base.connection.select_value(sql) }
      raise "the second caller never waited" if !thread.alive? || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      Thread.pass
    end
  end

  # Returns the outcomes of +first+ and +second+, +second+ arriving while
  # +first+ is held at +pause+.
  def race(first:, second:, pause:)
    reached, resume = pause_at(*pause)
    first_thread, = on_own_connection(first)
    expect(reached.pop(timeout: 10)).to be(true)
    second_thread, pid = on_own_connection(second)
    wait_until_blocked(second_thread, pid)
    resume << true
    [ first_thread.value, second_thread.value ]
  end

  def mails_of(kind)
    enqueued_jobs.count { |job| job["arguments"].first(2) == [ "GameSessionMailer", kind ] }
  end

  it "cancels after a link followed first" do
    outcomes = race(first: method(:follow_link), second: method(:cancel), pause: [ AttendanceAnswer, :record ])

    expect(outcomes).to eq([ "present", :cancelled ])
    expect(GameSession.exists?(game_session.id)).to be(false)
    expect(mails_of("cancelled")).to eq(1)
  end

  it "refuses a link followed during the cancellation, writing nothing" do
    outcomes = race(first: method(:cancel), second: method(:follow_link), pause: [ GameSessionMailer, :location_label ])

    expect(outcomes).to eq([ :cancelled, nil ])
    expect(GameSessionAttendance.where(game_session_id: game_session.id)).to be_empty
    expect(mails_of("cancelled")).to eq(1)
    expect(enqueued_jobs.map { |job| job["arguments"].first }).not_to include("PlayerResponseMailer")
  end

  it "forgets the answer of a link followed before a reschedule, even over an earlier answer" do
    GameSessionAttendance.create!(game_session: game_session, party_membership: player, status: "absent")

    outcomes = race(first: method(:follow_link), second: method(:reschedule), pause: [ AttendanceAnswer, :record ])

    expect(outcomes).to eq([ "present", :rescheduled ])
    expect(GameSessionAttendance.where(game_session_id: game_session.id)).to be_empty
    expect(mails_of("rescheduled")).to eq(1)
  end

  it "refuses a link followed during a reschedule" do
    outcomes = race(first: method(:reschedule), second: method(:follow_link), pause: [ described_class, :forget_answers ])

    expect(outcomes).to eq([ :rescheduled, nil ])
    expect(GameSessionAttendance.where(game_session_id: game_session.id)).to be_empty
  end
end
