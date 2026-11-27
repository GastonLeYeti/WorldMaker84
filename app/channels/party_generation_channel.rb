# Personal stream of an account carrying the outcome of the generation of its
# parties. Receive-only: the server pushes events (PartyGenerationJob), a
# client can neither trigger a generation nor broadcast anything.
class PartyGenerationChannel < ApplicationCable::Channel
  def subscribed
    stream_for current_user
  end
end
