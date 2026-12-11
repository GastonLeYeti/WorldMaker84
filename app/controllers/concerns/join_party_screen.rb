# Shared by the controllers that answer on the screen « Rejoindre une partie »
# (GET /rejoindre, the code entry and the answers to an invitation): the
# invitations received by the signed-in account and the rendering of the screen
# with the refusal to show. Invitations come from the PartyInvitationPolicy
# scope, nominative, pending and addressed to the account only; the game master
# is shown through PublicAccountProjection, never an e-mail.
module JoinPartyScreen
  extend ActiveSupport::Concern

  SCREEN_PATH = "/rejoindre".freeze

  private

  # Own pending nominative invitations of the signed-in account.
  def received_scope
    policy_scope(PartyInvitation).kind_nominative.pending.where(invited_user_id: current_user.id)
  end

  # Own pending invitations with the data the views need, oldest first.
  def received_invitations
    received_scope.includes(:party, :creator).order(:created_at, :id)
  end

  # Renders the screen. +code+ and +code_error+ feed the code field;
  # +refusals+ maps an invitation id to the written reason of its refusal.
  def render_join_screen(status: :ok, code: nil, code_error: nil, refusals: {})
    @code = code
    @code_error = code_error
    @refusals = refusals
    @invitations = received_invitations.to_a
    @game_masters = @invitations.to_h { |invitation| [ invitation.id, PublicAccountProjection.call(invitation.creator) ] }
    render "join_party_screens/show", status: status
  end
end
