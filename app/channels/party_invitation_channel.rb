# Personal stream of an account carrying the invitations it receives.
# Receive-only: the server pushes events (PartyInvitationsController), a client
# can neither invite nor broadcast anything.
class PartyInvitationChannel < ApplicationCable::Channel
  def subscribed
    stream_for current_user
  end
end
