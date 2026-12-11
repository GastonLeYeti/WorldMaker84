require "rails_helper"

# Acceptance (account theme preference): system (default), light or dark;
# anything else is refused by the model and by a database constraint.
RSpec.describe "User theme preference", type: :model do
  include ThemePreferenceHelpers
  it "has a theme preference column" do
    expect(theme_column).to be_present
  end

  it "defaults to system for a new account" do
    expect(create(:user).public_send(theme_column)).to eq("system")
  end

  it "defaults to system in the database for a directly inserted row" do
    User.insert!({ email: "direct@example.test", encrypted_password: "x", pseudo: "Direct",
                   readable_id: "#DIR-0001", created_at: Time.current, updated_at: Time.current })
    expect(User.find_by!(email: "direct@example.test").read_attribute(theme_column)).to eq("system")
  end

  %w[system light dark].each do |value|
    it "accepts #{value}" do
      user = create(:user)
      user.public_send(:"#{theme_column}=", value)
      expect(user).to be_valid
    end
  end

  [ "sepia", "", "DARK", "light ", "auto" ].each do |value|
    it "refuses #{value.inspect} in the model" do
      expect(refused_by_model?(create(:user), value)).to be(true)
    end

    it "refuses #{value.inspect} in the database (check constraint)" do
      user = create(:user)
      expect(refused_by_database?(user, value)).to be(true)
      expect(stored_theme(user)).to eq("system")
    end
  end

  it "refuses NULL in the database" do
    user = create(:user)
    expect(refused_by_database?(user, nil)).to be(true)
  end
end
