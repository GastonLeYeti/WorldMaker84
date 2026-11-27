module ApplicationCable
  # Base class of the channels. Channels only push data to the clients:
  # every mutation goes through HTTP with CSRF and Pundit.
  #
  # A connection without account (a TV screen, identified by its link) is
  # refused at subscription by every channel; only TvChannel lifts that guard
  # with +skip_callback+. A future channel is therefore account-only by default.
  class Channel < ActionCable::Channel::Base
    before_subscribe :require_account

    private

    # Rejects the subscription of a connection that carries no account and
    # halts the callback chain so that +subscribed+ (hence any stream) never runs.
    def require_account
      return if current_user.present?

      reject
      throw :abort
    end
  end
end
