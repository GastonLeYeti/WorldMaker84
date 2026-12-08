require "rails_helper"

# Acceptance: password reset e-mail, delivered with the :test method (ticket
# "Installer Devise", criterion 7).
RSpec.describe "Password reset", type: :request do
  include AccountsHelpers
  include ResetMailHelpers

  let(:email) { "player@example.com" }

  before do
    ActionMailer::Base.deliveries.clear
    create_user(email: email)
  end

  describe "POST /users/password for an existing user" do
    before { post "/users/password", params: { user: { email: email } } }

    it "adds exactly one e-mail to the test deliveries" do
      expect(ActionMailer::Base.deliveries.size).to eq(1)
    end

    it "addresses the e-mail to the user only" do
      mail = ActionMailer::Base.deliveries.last

      expect(mail.to).to eq([ email ])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end

    it "contains a reset link" do
      mail_parts_content(ActionMailer::Base.deliveries.last).each do |content|
        expect(content).to match(%r{/users/password/edit\?reset_password_token=})
      end
    end

    it "sends it from the configured non personal sender" do
      mail = ActionMailer::Base.deliveries.last

      expect(mail.from).to eq([ Devise.mailer_sender.to_s[/<?([^<>\s]+@[^<>\s]+)>?/, 1] ])
    end

    it "never stores the raw token given in the link" do
      mail_parts_content(ActionMailer::Base.deliveries.last).each do |content|
        raw_token = reset_token_in(content)

        expect(raw_token).to be_present
        expect(User.find_by!(email: email).reset_password_token).not_to eq(raw_token)
      end
    end
  end

  describe "POST /users/password for an unknown address" do
    it "sends no e-mail" do
      post "/users/password", params: { user: { email: "nobody@example.com" } }

      expect(ActionMailer::Base.deliveries).to be_empty
    end
  end

  describe "with CSRF protection enabled" do
    around { |example| with_forgery_protection { example.run } }

    it "sends no e-mail when the token is missing" do
      post "/users/password", params: { user: { email: email } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(ActionMailer::Base.deliveries).to be_empty
    end
  end
end
