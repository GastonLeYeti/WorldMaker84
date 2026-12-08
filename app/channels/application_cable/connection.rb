module ApplicationCable
  # Authenticates a WebSocket connection in one of two ways, never by a
  # header or a cookie of our own:
  # - a TV screen presents the secret of its link in the `tv_secret` query
  #   parameter and is identified by that link, without any account;
  # - everyone else is identified by the Devise session cookie, the same
  #   session as the HTTP requests.
  # A connection with neither is refused.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user, :tv_link

    def connect
      if request.params[:tv_secret].present?
        self.tv_link = find_verified_tv_link
      else
        self.current_user = find_verified_user
      end
    end

    private

    # User of the Devise session carried by the Warden proxy of the request;
    # rejects the connection when there is none.
    def find_verified_user
      warden = request.env["warden"]
      warden&.user(:user) || reject_unauthorized_connection
    end

    # Usable link matching the presented secret; rejects the connection otherwise.
    def find_verified_tv_link
      TvLink.find_usable_by_secret(request.params[:tv_secret]) || reject_unauthorized_connection
    end
  end
end
