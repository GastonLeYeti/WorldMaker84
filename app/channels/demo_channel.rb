# Demonstration channel of the technical skeleton: receive-only, without any
# action method. The server pushes messages with DemoChannel.broadcast_message;
# a client cannot make it broadcast anything.
class DemoChannel < ApplicationCable::Channel
  STREAM = "demo".freeze

  # Pushes +text+ to every subscriber of the demonstration stream.
  def self.broadcast_message(text)
    ActionCable.server.broadcast(STREAM, { message: text })
  end

  def subscribed
    stream_from STREAM
  end
end
