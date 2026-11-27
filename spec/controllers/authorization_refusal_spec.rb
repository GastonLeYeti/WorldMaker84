require "rails_helper"

# Acceptance: a refusal and an unknown record are the same 404 (ticket
# "Mettre en place Pundit", criteria 4 and 5).
RSpec.describe ApplicationController, type: :controller do
  include Devise::Test::ControllerHelpers
  include AccountsHelpers

  let(:user) { create_user(email: "player@example.com") }
  let(:forbidden) { create_user(email: "forbidden-owner@example.com") }
  let(:missing_id) { forbidden.id + 1_000_000 }

  controller do
    # Denied by the deny-by-default base policy.
    def show
      authorize User.find(params[:id]), policy_class: ApplicationPolicy
      render plain: "executed"
    end
  end

  # Identifier in a context that cannot be a coincidental number: `id=N`,
  # `"id":N`, a path segment `/N`, or the model name followed by N.
  def contextual_id_pattern(id)
    Regexp.union(/\bid\s*[=:]\s*"?#{id}\b/i, /"id"\s*:\s*"?#{id}\b/, %r{/#{id}\b}, /\buser\W{0,3}#{id}\b/i)
  end

  # True when the body shows the id in a revealing context that the static 404
  # page does not already contain (so a coincidence with that page is not a leak).
  def id_leaked_in?(body, id)
    pattern = contextual_id_pattern(id)
    body.match?(pattern) && !Rails.public_path.join("404.html").read.match?(pattern)
  end

  # Keys named after the resource attributes, or scalars equal to its id or
  # e-mail, anywhere in a parsed JSON body.
  def structured_leaks(body, record)
    leaks = []
    walk_json(JSON.parse(body)) do |key, value|
      leaks << key if %w[id email].include?(key.to_s)
      leaks << value if value == record.id || value == record.email
    end
    leaks
  end

  def walk_json(node, &block)
    case node
    when Hash then node.each { |key, value| yield(key, value); walk_json(value, &block) }
    when Array then node.each { |value| walk_json(value, &block) }
    end
  end

  # Pushes the users id sequence far above the forced ids used below, so that
  # records created by sequence never collide with them whatever the DB state.
  def advance_users_sequence
    ActiveRecord::Base.connection.execute(
      "SELECT setval(pg_get_serial_sequence('users', 'id'), 100_000)"
    )
  end

  before do
    advance_users_sequence
    routes.draw do
      devise_for :users
      resources :anonymous, only: %i[show]
    end
    sign_in user
  end

  %i[html json].each do |format|
    describe "as #{format}" do
      it "answers 404 (not 403, not 500) on an existing resource whose authorization is denied" do
        get :show, params: { id: forbidden.id }, format: format

        expect(response).to have_http_status(:not_found)
      end

      it "leaks neither the identifier nor the content of the denied resource in the body" do
        get :show, params: { id: forbidden.id }, format: format
        denied_body = response.body
        get :show, params: { id: missing_id }, format: format

        # Deterministic: never look for a bare number inside a document that
        # contains many (the static 404 page has SVG numbers).
        expect(denied_body).to eq(response.body)
        expect(denied_body).not_to include(forbidden.email)
        expect(id_leaked_in?(denied_body, forbidden.id)).to be(false)
        expect(denied_body).to eq(Rails.public_path.join("404.html").read) if format == :html
        expect(structured_leaks(denied_body, forbidden)).to be_empty if format == :json
      end

      it "answers 404 on an unknown identifier" do
        get :show, params: { id: missing_id }, format: format

        expect(response).to have_http_status(:not_found)
      end

      it "returns the same status and the same body for a denied resource and for an unknown one" do
        get :show, params: { id: forbidden.id }, format: format
        denied = [ response.status, response.body ]
        get :show, params: { id: missing_id }, format: format
        unknown = [ response.status, response.body ]

        expect(denied).to eq(unknown)
      end
    end
  end

  describe "whatever the identifier of the denied resource (no coincidence with the 404 page)" do
    [ 1, 4, 12, 28, 48, 100, 172, 404, 480 ].each do |id|
      it "stays a clean uniform 404 for id #{id}" do
        # Free the identifier first: a row may already hold it (sequence, residue).
        User.where(id: id).delete_all
        denied = User.create!(id: id, pseudo: "Owner", email: "owner-#{id}@example.com", password: valid_password)

        get :show, params: { id: denied.id }, format: :html
        expect(response).to have_http_status(:not_found)
        expect(response.body).to eq(Rails.public_path.join("404.html").read)
        expect(response.body).not_to include(denied.email)
        expect(id_leaked_in?(response.body, denied.id)).to be(false)
      end
    end
  end
end
