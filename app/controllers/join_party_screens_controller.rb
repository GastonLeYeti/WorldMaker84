# Screen « Rejoindre une partie »: the two coexisting entries to a table, the
# code to enter and the invitations received. Read-only: the actions post to
# PartyCodeJoinsController and ReceivedInvitationsController. Outside the party
# scope (the account is not a member yet).
class JoinPartyScreensController < ApplicationController
  include JoinPartyScreen

  # GET /rejoindre
  def show
    authorize PartyInvitation, :join?
    render_join_screen
  end
end
