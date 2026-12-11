# Dashboard of a signed-in user (target of the redirection after sign-in): the
# parties the user leads (« Vous menez »), the ones they play in (« Vous
# jouez ») and the closed ones (« Archives »).
#
# Every party comes from the PartyPolicy scope (memberships of current_user);
# the role that sorts a party into a list is read from PartyMembership only.
# A party played without a sheet yet links to the sheet creation screen.
# The next session still to come (read through the GameSession scope, open
# parties only) and the parties whose generation failed head the page.
# Pending nominative invitations come from the PartyInvitationPolicy scope
# (own invitations only), the inviter through its public projection.
# Only the name, status, closing date, a player count and the public projection
# of the game master reach the view.
class DashboardController < ApplicationController
  include JoinPartyScreen

  PATH = "/dashboard".freeze

  def show
    authorize Party, :index?
    parties = policy_scope(Party)
    @roles = roles_in(parties)
    @led, @played = parties.not_closed.order(created_at: :desc, id: :desc).partition { |party| @roles[party.id] == "gm" }
    @archives = parties.closed.order(closed_at: :desc, id: :desc).to_a
    @player_counts = player_counts(@led)
    @game_masters = game_masters(@played)
    @sheet_todo = sheetless(@played)
    @failed = @led.select(&:failed?)
    @invitations = received_scope.includes(:party, :creator).order(:created_at, :id).to_a
    @inviters = @invitations.to_h { |invitation| [ invitation.id, PublicAccountProjection.call(invitation.creator) ] }
    @next_session = next_session(@led + @played)
  end

  private

  # The next session still to come among the open parties of the user (earliest
  # start), read through the GameSession scope; nil when there is none.
  def next_session(parties)
    policy_scope(GameSession).where(party_id: parties.map(&:id)).where("starts_at > ?", Time.current)
                             .order(:starts_at, :id).includes(:party).first
  end

  # Role key of current_user in each party of +parties+, by party id.
  def roles_in(parties)
    PartyMembership.where(user_id: current_user.id, party_id: parties.select(:id)).pluck(:party_id, :role).to_h
  end

  # Number of players (game master excluded) of each party of +parties+, by party id.
  def player_counts(parties)
    PartyMembership.player.where(party_id: parties.map(&:id)).group(:party_id).count
  end

  # The parties of +parties+ where the user has no sheet yet (invitation
  # accepted, sheet to create). Own sheets only.
  def sheetless(parties)
    with_sheet = policy_scope(Character).where(user_id: current_user.id, party_id: parties.map(&:id)).pluck(:party_id)
    parties.reject { |party| with_sheet.include?(party.id) }
  end

  # Public projection (pseudo, readable identifier) of the game master of each
  # party of +parties+, by party id.
  def game_masters(parties)
    PartyMembership.gm.where(party_id: parties.map(&:id)).includes(:user)
                   .to_h { |membership| [ membership.party_id, PublicAccountProjection.call(membership.user) ] }
  end
end
