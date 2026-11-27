require "rails_helper"

# Acceptance (ticket "Configurer Action Cable + squelette Vite/React"):
# the cable connection is authenticated through the Devise session.
RSpec.describe "ApplicationCable::Connection", type: :channel do
  include AccountsHelpers
  include CableHelpers

  # Resolved lazily so that a missing class fails the examples, not the load.
  before { self.class._connection_class = ApplicationCable::Connection }

  def connect_with(env)
    connect "/cable", env: env
  end

  describe "anonymous visitor" do
    it "is rejected when no Devise session is attached to the request" do
      expect { connect_with({ "warden" => warden_proxy_for }) }.to have_rejected_connection
    end

    it "is rejected when the request carries no Warden proxy at all" do
      expect { connect "/cable" }.to have_rejected_connection
    end

    it "is rejected when the session forges the key of a user that does not exist" do
      forged = { "warden.user.user.key" => [ [ 0 ], "forged-salt" ] }
      proxy = warden_proxy_for(session: forged)

      expect { connect_with({ "warden" => proxy }) }.to have_rejected_connection
    end

    it "is rejected when a user id is only passed as a query parameter" do
      user = create_user

      expect { connect "/cable", params: { user_id: user.id } }.to have_rejected_connection
    end

    it "is rejected when a user id is only passed as a header" do
      user = create_user

      expect { connect "/cable", headers: { "X-User-Id" => user.id.to_s } }.to have_rejected_connection
    end
  end

  describe "authenticated user" do
    it "is accepted and identified by current_user" do
      user = create_user

      connect_with(devise_env_for(user))

      expect(connection.current_user).to eq(user)
    end

    it "is identified as the signed-in user and not as another account" do
      user = create_user(email: "one@example.com")
      create_user(email: "two@example.com")

      connect_with(devise_env_for(user))

      expect(connection.current_user.email).to eq("one@example.com")
    end
  end
end
