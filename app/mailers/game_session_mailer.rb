# E-mails of the "notification de séances" category: a session proposed by the
# game master, then rescheduled, followed up and reminded. One message per player, from the service
# address only (no Reply-To), carrying the two answer links of that player and
# no other member's address. The links are issued when the message is built, so
# each delivery has its own tokens.
class GameSessionMailer < ApplicationMailer
  default from: -> { Devise.mailer_sender }

  def proposed = compose(:proposed)
  def rescheduled = compose(:rescheduled)
  def follow_up = compose(:follow_up)
  def reminder = compose(:reminder)

  helper_method :game_session_location

  private

  # "Autre lieu" shows the free text; the other locations their label.
  def game_session_location(game_session)
    return game_session.location_details if game_session.other?

    I18n.t("activerecord.attributes.game_session.locations.#{game_session.location}")
  end

  # Sends nothing when the session or the member is gone, or the session has
  # already started (the links would be useless).
  def compose(kind)
    @game_session = GameSession.find_by(id: params[:game_session_id])
    membership = PartyMembership.includes(:user).find_by(id: params[:party_membership_id])
    return if @game_session.nil? || membership.nil? || membership.party_id != @game_session.party_id
    return if @game_session.started? || membership.user.deleted?

    @kind = kind
    @pseudo = membership.user.pseudo
    @present_url = answer_url(membership, "present")
    @absent_url = answer_url(membership, "absent")
    mail(to: membership.user.email, subject: I18n.t("game_session_mailer.#{kind}.subject"), template_name: "session_notice")
  end

  def answer_url(membership, status)
    secret = GameSessionResponseToken.issue(game_session: @game_session, party_membership: membership, status: status)
    attendance_link_url(token: secret)
  end
end
