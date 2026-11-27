# Test-only mutation route used by the CSRF acceptance specs. It never exists
# in the application: the routes are drawn per example and reloaded afterwards.
module CsrfProbe
  # Counts the mutations that actually reached the controller.
  class Counter
    class << self
      attr_accessor :mutations
    end
    self.mutations = 0
  end

  def define_csrf_probe
    stub_const("CsrfProbeController", Class.new(ApplicationController) do
      # Test controller: it handles no resource, so Pundit verification is skipped.
      skip_after_action :verify_authorized

      def show
        render inline: "<head><%= csrf_meta_tags %></head>", layout: false
      end

      def create = mutate
      def update = mutate
      def destroy = mutate

      private

      def mutate
        CsrfProbe::Counter.mutations += 1
        render json: { ok: true }
      end
    end)
    CsrfProbe::Counter.mutations = 0
    Rails.application.routes.draw do
      devise_for :users
      get "csrf_probe" => "csrf_probe#show"
      post "csrf_probe" => "csrf_probe#create"
      patch "csrf_probe" => "csrf_probe#update"
      delete "csrf_probe" => "csrf_probe#destroy"
    end
  end

  def csrf_meta_token
    get "/csrf_probe"
    response.body[/<meta name="csrf-token" content="([^"]+)"/, 1]
  end

  JSON_HEADERS = { "ACCEPT" => "application/json", "CONTENT_TYPE" => "application/json" }.freeze

  def mutate_json(verb, token: nil)
    headers = JSON_HEADERS.dup
    headers["X-CSRF-Token"] = token if token
    public_send(verb, "/csrf_probe", params: { name: "x" }.to_json, headers: headers)
  end
end
