# Helpers for the "scheduled follow-up (48 h) and reminder (24 h) e-mails of a
# session" acceptance specs.
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# only drive the existing entry points and the job queue):
# - GameSessionPlanning.propose / .change / .remove schedule, reschedule and
#   neutralize the jobs; the jobs are Active Job jobs enqueued with a future
#   time (`set(wait_until: ...)` or equivalent), so that Solid Queue persists
#   them in the database. Their arguments survive a JSON round trip.
# - the follow-up is delivered 48 h before the start to the players who have
#   not answered at delivery time and whose "follow_up" notification category
#   is not turned off, when `follow_up_enabled` is set on the session; the
#   reminder 24 h before the start to every participant, game master included,
#   whose "reminder_24h" category is not turned off. Recipients are chosen when
#   the job runs. The categories are independent: "sessions" and
#   "reminder_24h" have no effect on the follow-up, "follow_up" none on the
#   reminder. The "follow_up" category key is the one stored by
#   NotificationPreference (added by the notification category ticket).
# - turning `follow_up_enabled` on after the proposal, without moving the
#   start, schedules the follow-up once; making the setting read-only after
#   the proposal (change refused with an error) is accepted instead.
# - both e-mails are delivered with `deliver_later`, from the service address,
#   with the two answer links `/seances/reponse/<token>` ("Je serai là",
#   "Je ne peux pas") issued by GameSessionResponseToken.issue.
# - nothing is delivered for a deleted session, an old start, or a deadline
#   already past; such jobs finish without error.
#
# The specs never distinguish the e-mails by subject: the time window of a
# delivery tells which one it is (proposal at once, follow-up at D - 48 h,
# reminder at D - 24 h).
module GameSessionReminderHelpers
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  LINK_PATTERN = %r{/seances/reponse/([A-Za-z0-9_-]{43})}
  # Tolerance around a deadline: a job may run up to a few minutes after it.
  MARGIN = 5.minutes
  # Guard against a job that keeps enqueuing jobs due at once.
  MAX_ROUNDS = 50

  def now = Time.utc(2026, 10, 20, 12, 0)
  def session_start = Time.utc(2026, 11, 7, 18, 0)

  # Party with its game master and `players` players: [party, gm (User), players (PartyMembership)].
  def build_table(players: 2)
    party = create(:party)
    gm = create(:user)
    create(:party_membership, :game_master, party: party, user: gm)
    [ party, gm, Array.new(players) { create(:party_membership, :player, party: party) } ]
  end

  def propose(party, gm, starts_at: session_start, **attributes)
    game_session = GameSessionPlanning.propose(
      party: party, author: gm,
      attributes: { starts_at: starts_at, duration_minutes: 180, location: "online" }.merge(attributes)
    )
    raise "proposal refused: #{game_session.errors.full_messages.to_sentence}" unless game_session.persisted?

    game_session
  end

  # Moves the clock to +time+ and runs every job due by then (including the
  # e-mail deliveries those jobs enqueue). An error raised by a job fails the
  # example. Returns the e-mails delivered during the run.
  def run_jobs_until(time)
    travel_to(time)
    before = ActionMailer::Base.deliveries.size
    MAX_ROUNDS.times do
      break if due_jobs.empty?

      perform_enqueued_jobs(at: Time.current)
    end
    raise "jobs keep being enqueued at #{time}" if due_jobs.any?

    ActionMailer::Base.deliveries.drop(before)
  end

  def due_jobs = enqueued_jobs.select { |job| job[:at].nil? || job[:at].to_f <= Time.current.to_f }

  # Jobs of the application (not the e-mail deliveries) scheduled in the future.
  def scheduled_jobs
    enqueued_jobs.reject { |job| job["job_class"] == "ActionMailer::MailDeliveryJob" || job[:at].nil? }
  end

  def emails_of(members) = members.map { |member| member.user.email }
  def recipients(mails) = mails.flat_map(&:to)
  def mails_to(mails, member) = mails.select { |mail| mail.to == [ member.user.email ] }

  def body_of(mail) = (mail.html_part || mail).body.decoded
  def text_of(mail) = (mail.text_part || mail).body.decoded
  def tokens_of(mail) = (body_of(mail) + text_of(mail)).scan(LINK_PATTERN).flatten.uniq

  # Token of the link labelled +label+ in the HTML part of +mail+.
  def token_labelled(mail, label)
    anchor = Nokogiri::HTML(body_of(mail)).css("a[href]").find { |link| link.text.squish == label }
    anchor && anchor["href"][LINK_PATTERN, 1]
  end

  # Turns the notification +category+ off for +account+ (a User or a PartyMembership).
  def turn_off(account, category)
    user = account.is_a?(User) ? account : account.user
    create(:notification_preference, user: user, category: NotificationPreference.categories.fetch(category),
                                     enabled: false)
  end

  def answer(game_session, member, status)
    AttendanceAnswer.record(game_session: game_session, party_membership: member,
                            status: GameSessionAttendance.statuses.fetch(status))
  end
end
