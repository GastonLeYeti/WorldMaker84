require "rails_helper"

# Acceptance (ticket "Jobs programmés : relance 48h, rappel 24h, annulation à la
# suppression"). The contract is described at the top of
# spec/support/game_session_reminder_helpers.rb: the specs drive
# GameSessionPlanning and the job queue only, D being the start of the session.
#
# Not automatable here: the Solid Queue worker running a job scheduled before a
# redeployment (approached by the JSON round trip below and by the production
# queue adapter; checked by hand with `bin/jobs` and a session proposed a few
# minutes ahead).
RSpec.describe "Scheduled follow-up and reminder e-mails of a session", type: :job do
  include GameSessionReminderHelpers

  # The clock is frozen before the records are created.
  before do
    travel_to(now)
    ActionMailer::Base.deliveries.clear
  end

  after { travel_back }

  let!(:table) { build_table(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:j1) { table[2][0] }
  let(:j2) { table[2][1] }
  let(:players) { table[2] }
  let(:follow_up_time) { session_start - 48.hours }
  let(:reminder_time) { session_start - 24.hours }

  # Proposes the session and delivers the proposal e-mails at once.
  def propose_and_flush(**attributes)
    game_session = propose(party, gm, **attributes)
    run_jobs_until(Time.current)
    game_session
  end

  describe "criterion: a deleted session sends no follow-up nor reminder, and leaves no failed job" do
    it "sends nothing at D - 48 h nor at D - 24 h once its game master has deleted it" do
      game_session = propose_and_flush
      GameSessionPlanning.remove(game_session: game_session)
      # The cancellation e-mail itself is legitimate and is delivered at once; it carries no response link.
      cancellation_mails = run_jobs_until(Time.current)
      expect(cancellation_mails.flat_map { |mail| tokens_of(mail) }).to be_empty

      mails = run_jobs_until(follow_up_time + GameSessionReminderHelpers::MARGIN) +
              run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN) +
              run_jobs_until(session_start + 1.day)

      expect(mails).to be_empty
      expect(enqueued_jobs).to be_empty
    end
  end

  describe "criterion: nothing is sent for a deadline already past" do
    it "sends no follow-up when the session starts within 48 h of the proposal, but the reminder once" do
      start = now + 30.hours
      proposal_mails = propose(party, gm, starts_at: start).then { run_jobs_until(now) }

      expect(recipients(proposal_mails)).to match_array(emails_of(players))
      expect(run_jobs_until(start - 24.hours - GameSessionReminderHelpers::MARGIN)).to be_empty

      reminders = run_jobs_until(start - 24.hours + GameSessionReminderHelpers::MARGIN)
      players.each { |member| expect(mails_to(reminders, member).size).to eq(1) }
    end

    it "sends neither follow-up nor reminder when the session starts within 24 h of the proposal" do
      start = now + 10.hours
      proposal_mails = propose(party, gm, starts_at: start).then { run_jobs_until(now) }

      expect(recipients(proposal_mails)).to match_array(emails_of(players))
      expect(run_jobs_until(start + 2.days)).to be_empty
      expect(enqueued_jobs).to be_empty
    end

    it "sends nothing when the queue only runs once the session has started" do
      propose_and_flush

      expect(run_jobs_until(session_start + 1.hour)).to be_empty
      expect(enqueued_jobs).to be_empty
    end
  end

  describe "criterion: the follow-up reaches only the players without an answer at D - 48 h" do
    let!(:j3) { create(:party_membership, :player, party: party) }

    it "is sent to J1 only (J2 answered meanwhile, J3 had answered)" do
      game_session = propose_and_flush
      answer(game_session, j3, "present")
      run_jobs_until(follow_up_time - 1.day)
      answer(game_session, j2, "maybe")
      # The « player answered » e-mail to the game master is legitimate and goes out at once.
      expect(recipients(run_jobs_until(Time.current))).not_to include(*emails_of(players))

      expect(run_jobs_until(follow_up_time - GameSessionReminderHelpers::MARGIN)).to be_empty

      follow_ups = run_jobs_until(follow_up_time + GameSessionReminderHelpers::MARGIN)
      expect(recipients(follow_ups)).to eq(emails_of([ j1 ]))
    end

    it "is sent to nobody when the follow-up is turned off on the session" do
      propose_and_flush(follow_up_enabled: false)

      expect(run_jobs_until(follow_up_time + GameSessionReminderHelpers::MARGIN)).to be_empty
    end
  end

  describe "criterion: the reminder reaches the players who kept the « rappel 24 h » category" do
    it "sends exactly one reminder to J1 and none to J2 (category turned off)" do
      turn_off(j2, "reminder_24h")
      propose_and_flush
      run_jobs_until(reminder_time - GameSessionReminderHelpers::MARGIN)

      reminders = run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN)
      expect(mails_to(reminders, j1).size).to eq(1)
      expect(mails_to(reminders, j2)).to be_empty

      expect(recipients(run_jobs_until(session_start + 1.day)) & emails_of(players)).to be_empty
    end
  end

  describe "criterion: the game master receives the reminder according to his own « rappel 24 h » setting" do
    let(:other_table) { build_table(players: 1) }
    let(:m2) { other_table[1] }
    let!(:stranger) { create(:user) }

    it "sends none to M (category turned off), exactly one to M2 for his session, none of S to a foreign account" do
      turn_off(gm, "reminder_24h")
      propose_and_flush
      propose(other_table[0], m2)
      run_jobs_until(Time.current)
      run_jobs_until(reminder_time - GameSessionReminderHelpers::MARGIN)

      reminders = run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN)
      expect(reminders.select { |mail| mail.to == [ gm.email ] }).to be_empty
      expect(reminders.select { |mail| mail.to == [ m2.email ] }.size).to eq(1)
      expect(recipients(reminders)).not_to include(stranger.email)
      expect(recipients(reminders)).to match_array(emails_of(players) + [ m2.email ] + emails_of(other_table[2]))
    end

    it "sends exactly one reminder to the game master who kept the category" do
      propose_and_flush

      reminders = run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN)
      expect(reminders.select { |mail| mail.to == [ gm.email ] }.size).to eq(1)
      expect(recipients(run_jobs_until(session_start + 1.day))).not_to include(gm.email)
    end
  end

  describe "criterion: the follow-up follows the « relance » notification category of each player" do
    it "reaches J2 (category on) and not J1 (category turned off), neither having answered" do
      turn_off(j1, "follow_up")
      propose_and_flush
      run_jobs_until(follow_up_time - GameSessionReminderHelpers::MARGIN)

      follow_ups = run_jobs_until(follow_up_time + GameSessionReminderHelpers::MARGIN)
      expect(mails_to(follow_ups, j2).size).to eq(1)
      expect(mails_to(follow_ups, j1)).to be_empty
    end
  end

  describe "criterion: the « relance », « notification de séances » and « rappel 24 h » categories are independent" do
    it "sends the follow-up to J1 only and the reminder to J2 only" do
      turn_off(j1, "sessions")
      turn_off(j1, "reminder_24h")
      turn_off(j2, "follow_up")
      propose_and_flush

      follow_ups = run_jobs_until(follow_up_time + GameSessionReminderHelpers::MARGIN)
      expect(mails_to(follow_ups, j1).size).to eq(1)
      expect(mails_to(follow_ups, j2)).to be_empty

      reminders = run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN)
      expect(mails_to(reminders, j2).size).to eq(1)
      expect(mails_to(reminders, j1)).to be_empty
    end
  end

  describe "criterion: turning the follow-up on after the proposal, without moving the date, sends it once" do
    it "sends the follow-up once to each player without an answer, or refuses the change and sends none" do
      game_session = propose_and_flush(follow_up_enabled: false)
      run_jobs_until(now + 1.day)
      changed = GameSessionPlanning.change(game_session: game_session, attributes: { follow_up_enabled: true })
      run_jobs_until(Time.current)
      GameSessionPlanning.change(game_session: game_session.reload, attributes: { message: "Pensez aux dés" })
      run_jobs_until(Time.current)
      run_jobs_until(follow_up_time - GameSessionReminderHelpers::MARGIN)

      follow_ups = run_jobs_until(follow_up_time + GameSessionReminderHelpers::MARGIN)
      if game_session.reload.follow_up_enabled
        players.each { |member| expect(mails_to(follow_ups, member).size).to eq(1) }
      else
        expect(changed.errors).not_to be_empty
        expect(recipients(follow_ups) & emails_of(players)).to be_empty
      end
    end
  end

  describe "criterion: a change of date reschedules the jobs, without duplicate" do
    it "sends nothing at the old deadlines and each e-mail once at the new ones (D' later)" do
      game_session = propose_and_flush
      new_start = session_start + 3.days
      run_jobs_until(now + 1.day)
      GameSessionPlanning.change(game_session: game_session, attributes: { starts_at: new_start })
      run_jobs_until(Time.current)

      expect(recipients(run_jobs_until(follow_up_time + GameSessionReminderHelpers::MARGIN)) & emails_of(players)).to be_empty
      expect(recipients(run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN)) & emails_of(players)).to be_empty
      expect(run_jobs_until(new_start - 48.hours - GameSessionReminderHelpers::MARGIN)).to be_empty

      follow_ups = run_jobs_until(new_start - 48.hours + GameSessionReminderHelpers::MARGIN)
      expect(recipients(follow_ups)).to match_array(emails_of(players))
      expect(run_jobs_until(new_start - 24.hours - GameSessionReminderHelpers::MARGIN)).to be_empty

      reminders = run_jobs_until(new_start - 24.hours + GameSessionReminderHelpers::MARGIN)
      players.each { |member| expect(mails_to(reminders, member).size).to eq(1) }

      expect(recipients(run_jobs_until(new_start + 1.day)) & emails_of(players)).to be_empty
    end

    it "sends each e-mail once at the new deadlines and nothing at the old ones (D' earlier)" do
      game_session = propose_and_flush
      new_start = session_start - 5.days
      GameSessionPlanning.change(game_session: game_session, attributes: { starts_at: new_start })
      run_jobs_until(Time.current)

      follow_ups = run_jobs_until(new_start - 48.hours + GameSessionReminderHelpers::MARGIN)
      players.each { |member| expect(mails_to(follow_ups, member).size).to eq(1) }

      reminders = run_jobs_until(new_start - 24.hours + GameSessionReminderHelpers::MARGIN)
      players.each { |member| expect(mails_to(reminders, member).size).to eq(1) }

      expect(recipients(run_jobs_until(session_start + 1.day)) & emails_of(players)).to be_empty
      expect(enqueued_jobs).to be_empty
    end

    it "keeps a single reminder when something else than the date changes" do
      game_session = propose_and_flush
      GameSessionPlanning.change(game_session: game_session, attributes: { message: "Pensez aux dés" })
      run_jobs_until(Time.current)
      run_jobs_until(reminder_time - GameSessionReminderHelpers::MARGIN)

      reminders = run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN)
      players.each { |member| expect(mails_to(reminders, member).size).to eq(1) }
    end
  end

  describe "criterion: form of the follow-up and reminder e-mails" do
    let!(:game_session) { propose_and_flush }
    let(:proposal_mails) { ActionMailer::Base.deliveries.dup }
    let!(:follow_ups) { proposal_mails && run_jobs_until(follow_up_time + GameSessionReminderHelpers::MARGIN) }
    let!(:reminders) { run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN) }
    let(:mails) { follow_ups + mails_to(reminders, j1) + mails_to(reminders, j2) }

    it "delivers one follow-up and one reminder to each player" do
      players.each do |member|
        expect(mails_to(follow_ups, member).size).to eq(1)
        expect(mails_to(reminders, member).size).to eq(1)
      end
    end

    it "come from the service address, with one recipient, no copy and no Reply-To" do
      expect(mails.size).to eq(4)
      mails.each do |mail|
        expect(mail.from).to eq([ Mail::Address.new(Devise.mailer_sender).address ])
        expect(mail.to.size).to eq(1)
        expect(mail.cc.to_a + mail.bcc.to_a).to be_empty
        expect(mail.reply_to).to be_blank
      end
    end

    it "contain the address of no other member" do
      everyone = emails_of(players) + [ gm.email ]
      expect(mails.size).to eq(4)
      mails.each do |mail|
        (everyone - mail.to).each do |address|
          expect(mail.to_s + body_of(mail) + text_of(mail)).not_to include(address)
        end
      end
    end

    it "contain the two answer links « Je serai là » and « Je ne peux pas », and no « peut-être » link" do
      expect(mails.size).to eq(4)
      mails.each do |mail|
        html = Nokogiri::HTML(body_of(mail))
        anchors = html.css("a[href]").select { |link| link["href"].match?(GameSessionReminderHelpers::LINK_PATTERN) }
        expect(anchors.map { |link| link.text.squish }).to contain_exactly("Je serai là", "Je ne peux pas")
        expect(html.css("a").map(&:text).join(" ")).not_to match(/peut-être/i)
        expect(text_of(mail).scan(GameSessionReminderHelpers::LINK_PATTERN).flatten.uniq.size).to eq(2)
      end
    end

    it "carry tokens distinct between recipients and between deliveries (proposal, follow-up, reminder)" do
      all_mails = proposal_mails + mails
      tokens = all_mails.flat_map { |mail| tokens_of(mail) }

      expect(all_mails.size).to eq(6)
      expect(tokens.size).to eq(12)
      expect(tokens.uniq.size).to eq(tokens.size)
    end
  end

  describe "criterion: the token of the last delivery works even when the previous one was consumed" do
    it "records the answer of the reminder link after the proposal link was used" do
      game_session = propose_and_flush
      proposal = mails_to(ActionMailer::Base.deliveries.to_a, j1).sole
      expect(GameSessionResponseToken.redeem(token_labelled(proposal, "Je serai là"))).to eq("present")

      reminder = mails_to(run_jobs_until(reminder_time + GameSessionReminderHelpers::MARGIN), j1).sole
      absent_token = token_labelled(reminder, "Je ne peux pas")

      expect(tokens_of(reminder)).not_to include(*tokens_of(proposal))
      expect(GameSessionResponseToken.redeem(absent_token)).to eq("absent")
      expect(game_session.reload.response_status_of(j1)).to eq("absent")
    end
  end

  describe "criterion: a redeployment between the scheduling and the deadline does not prevent the delivery" do
    it "schedules the follow-up and the reminder as queued jobs at D - 48 h and D - 24 h" do
      propose(party, gm)

      times = scheduled_jobs.map { |job| Time.zone.at(job[:at]).utc }
      expect(times).to include(be_within(GameSessionReminderHelpers::MARGIN).of(follow_up_time))
      expect(times).to include(be_within(GameSessionReminderHelpers::MARGIN).of(reminder_time))
    end

    it "delivers the follow-up and the reminder from their JSON payloads alone, the in-memory queue being lost" do
      propose(party, gm)
      run_jobs_until(Time.current)
      payloads = scheduled_jobs.sort_by { |job| job[:at] }
                               .map { |job| [ job[:at], JSON.generate(job.reject { |key, _| key.is_a?(Symbol) }) ] }
      clear_enqueued_jobs

      mails = payloads.flat_map do |at, payload|
        travel_to(Time.zone.at(at) + 1.second)
        ActiveJob::Base.execute(JSON.parse(payload))
        run_jobs_until(Time.current)
      end

      players.each { |member| expect(mails_to(mails, member).size).to eq(2) }
    end

    it "uses the database-backed Solid Queue adapter in production" do
      production = Rails.root.join("config/environments/production.rb").read

      expect(production).to match(/^\s*config\.active_job\.queue_adapter\s*=\s*:solid_queue/)
    end
  end
end
