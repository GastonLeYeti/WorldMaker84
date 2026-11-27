require "rails_helper"

# Acceptance (ticket "Protection CSRF garantie sur toute mutation"): every
# mutation (POST, PATCH, DELETE), in JSON as in HTML, is rejected without a
# valid CSRF token, and an honest call carrying the token goes through.
RSpec.describe "CSRF protection on every mutation", type: :request do
  include AccountsHelpers
  include CsrfProbe

  let!(:user) { create_user }

  around { |example| with_forgery_protection { example.run } }
  before { define_csrf_probe }
  after { Rails.application.reload_routes! }

  def sign_in_with_valid_token
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token, user: { email: user.email, password: valid_password } }
    expect(signed_in?).to be(true)
  end

  describe "a signed-in user sending a JSON mutation without CSRF token" do
    before { sign_in_with_valid_token }

    %i[post patch delete].each do |verb|
      it "rejects JSON #{verb.upcase} with 422" do
        mutate_json(verb)

        expect(response).to have_http_status(:unprocessable_content)
      end

      it "does not execute the #{verb.upcase} mutation" do
        mutate_json(verb)

        expect(CsrfProbe::Counter.mutations).to eq(0)
      end
    end
  end

  describe "a signed-in user sending a mutation with an invalid CSRF token" do
    before { sign_in_with_valid_token }

    %i[post patch delete].each do |verb|
      it "rejects a JSON #{verb.upcase} with a forged token" do
        mutate_json(verb, token: "forged-token")

        expect(response).to have_http_status(:unprocessable_content)
        expect(CsrfProbe::Counter.mutations).to eq(0)
      end

      it "rejects a JSON #{verb.upcase} with a token issued to another session" do
        other_session_token = open_session { |other| other.get "/users/sign_in" }.response.body[/csrf-token" content="([^"]+)"/, 1]

        mutate_json(verb, token: other_session_token)

        expect(response).to have_http_status(:unprocessable_content)
        expect(CsrfProbe::Counter.mutations).to eq(0)
      end

      it "rejects an HTML form #{verb.upcase} with a forged authenticity_token" do
        public_send(verb, "/csrf_probe", params: { authenticity_token: "forged-token", name: "x" })

        expect(response).to have_http_status(:unprocessable_content)
        expect(CsrfProbe::Counter.mutations).to eq(0)
      end

      it "rejects an HTML form #{verb.upcase} without authenticity_token" do
        public_send(verb, "/csrf_probe", params: { name: "x" })

        expect(response).to have_http_status(:unprocessable_content)
        expect(CsrfProbe::Counter.mutations).to eq(0)
      end
    end
  end

  describe "a signed-in user sending a JSON mutation with the valid token in the X-CSRF-Token header" do
    before { sign_in_with_valid_token }

    %i[post patch delete].each do |verb|
      it "accepts JSON #{verb.upcase}" do
        mutate_json(verb, token: csrf_meta_token)

        expect(response).to have_http_status(:ok)
        expect(CsrfProbe::Counter.mutations).to eq(1)
      end
    end
  end

  describe "an anonymous visitor sending a JSON mutation without token" do
    it "does not execute the mutation" do
      mutate_json(:post)

      expect(CsrfProbe::Counter.mutations).to eq(0)
      expect(response).not_to have_http_status(:ok)
    end
  end

  describe "global configuration" do
    it "states the rejection strategy in ApplicationController (protect_from_forgery with: :exception)" do
      source = code_lines("app/controllers/application_controller.rb").join

      expect(source).to match(/protect_from_forgery\s+with:\s*:exception/)
    end

    it "never degrades to a null session in ApplicationController" do
      source = code_lines("app/controllers/application_controller.rb").join

      expect(source).not_to match(/null_session|reset_session/)
    end

    it "does not disable forgery protection in any environment but test" do
      offenders = Rails.root.glob("config/**/*.rb").reject { |file| file.basename.to_s == "test.rb" }
                       .select { |file| file.read.lines.reject { |l| l.strip.start_with?("#") }.join.match?(/allow_forgery_protection\s*=\s*false/) }

      expect(offenders.map(&:to_s)).to be_empty
    end
  end
end
