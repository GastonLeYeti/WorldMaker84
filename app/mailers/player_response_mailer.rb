# E-mail of the "réponse d'un joueur" category: tells the game master that a
# player answered a session. One message, from the service address only (no
# Reply-To), to the game master alone. It carries the player's pseudo, never an
# address, and neither a link nor a token. Dates are shown in UTC.
class PlayerResponseMailer < ApplicationMailer
  default from: -> { Devise.mailer_sender }

  helper_method :game_session_location

  # Params: game_session_id, party_membership_id (the answering member), status.
  def answered
    @game_session = GameSession.find_by(id: params[:game_session_id])
    membership = PartyMembership.includes(:user).find_by(id: params[:party_membership_id])
    return if @game_session.nil? || membership.nil? || membership.party_id != @game_session.party_id || membership.gm?

    game_master = @game_session.party.party_memberships.gm.includes(:user).first&.user
    return if game_master.nil? || game_master.deleted? || !game_master.notification_enabled?(:player_response)

    @pseudo = membership.user.pseudo
    @status = GameSessionAttendance.statuses.fetch(params[:status])
    mail(to: game_master.email, subject: I18n.t("player_response_mailer.answered.subject", pseudo: @pseudo))
  end

  private

  # "Autre lieu" shows the free text; the other locations their label.
  def game_session_location(game_session)
    return game_session.location_details if game_session.other?

    I18n.t("activerecord.attributes.game_session.locations.#{game_session.location}")
  end
end
