# Helpers for the "e-mail to the game master when a player answers" specs.
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# only observe behaviour):
# - the e-mail is queued from the common write point `AttendanceAnswer.record`,
#   after the answer is committed, as a mail delivery job (`deliver_later`):
#   nothing is delivered inside the request or the call;
# - the job carries identifiers only (no serialized record, no address);
# - once the queue is run, the game master of the party receives one message
#   per answer actually created or changed, unless his `player_response`
#   category is off or the answer is his own;
# - the message is identified by its single recipient, the game master's
#   address: no other e-mail goes to him in these flows.
module PlayerResponseMailHelpers
  include ActiveJob::TestHelper

  def deliveries = ActionMailer::Base.deliveries
  def mail_jobs = enqueued_jobs.select { |job| job["job_class"] == "ActionMailer::MailDeliveryJob" }
  def mails_to(user) = deliveries.select { |mail| Array(mail.to).include?(user.email) }
  def html_of(mail) = (mail.html_part || mail).body.decoded
  def text_of(mail) = (mail.text_part || mail).body.decoded
  def whole_of(mail) = mail.header.to_s + html_of(mail) + text_of(mail)

  def disable_category(user, category)
    create(:notification_preference, user: user, category: NotificationPreference.categories.fetch(category.to_s),
                                     enabled: false)
  end

  # Records an answer through the common write point.
  def record_answer(game_session, membership, status, now: Time.current)
    AttendanceAnswer.record(game_session: game_session, party_membership: membership, status: status, now: now)
  end

  # Runs the queued jobs and returns the messages delivered to +user+ meanwhile.
  def delivered_to(user)
    perform_enqueued_jobs
    mails_to(user)
  end
end
