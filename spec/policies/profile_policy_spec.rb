require "rails_helper"

# The profile page concerns the signed-in account only: signed in is the sole condition.
RSpec.describe ProfilePolicy do
  include AccountsHelpers

  let(:user) { create_user(email: "profile-policy@example.com") }

  %i[show? update?].each do |action|
    it "allows #{action} to a signed-in user" do
      expect(described_class.new(user, :profile).public_send(action)).to be(true)
    end

    it "denies #{action} when there is no user" do
      expect(described_class.new(nil, :profile).public_send(action)).to be(false)
    end
  end
end
