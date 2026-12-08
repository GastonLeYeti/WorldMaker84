# Helpers shared by the Action Cable and Vite skeleton specs.
#
# They never reference ApplicationCable at load time, so that a missing
# connection class makes the examples fail (feature absent) instead of
# breaking the whole suite load.
module CableHelpers
  # Builds a real Warden proxy over a fresh session, as the Warden middleware
  # does for a web request, optionally signed in as +user+.
  def warden_proxy_for(user = nil, session: {})
    env = { "rack.session" => session }
    Devise.configure_warden!
    # Warden::Manager#initialize deletes :default_strategies from the config it
    # receives: hand it a copy so the real Devise configuration stays intact.
    manager = Warden::Manager.new(nil, Devise.warden_config.dup)
    proxy = Warden::Proxy.new(env, manager)
    env["warden"] = proxy
    proxy.set_user(user, scope: :user, store: true) if user
    proxy
  end

  # Rack env entries that carry an authenticated (or anonymous) Devise session.
  def devise_env_for(user = nil)
    { "warden" => warden_proxy_for(user) }
  end

  # Loads every application class so that channel classes can be discovered
  # without knowing the name the developer gave to the demonstration channel.
  def application_channel_classes
    Rails.application.eager_load!
    raise "ApplicationCable::Channel is missing (no Action Cable setup yet)" unless defined?(ApplicationCable::Channel)

    ApplicationCable::Channel.descendants.reject { |klass| klass.name.nil? }
  end

  # The demonstration channel (other business channels may coexist with it).
  def demo_channel_class
    application_channel_classes
    raise "DemoChannel is missing" unless defined?(DemoChannel)

    DemoChannel
  end

  # Names of the routes (HTTP verb and path) of the application.
  def application_route_paths
    Rails.application.routes.routes.map { |route| route.path.spec.to_s.sub("(.:format)", "") }
  end
end
