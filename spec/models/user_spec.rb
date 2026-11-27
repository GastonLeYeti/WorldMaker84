require "rails_helper"

# Acceptance: minimal User model backed by Devise (ticket "Installer Devise",
# criteria 2 and 4). `User` is only referenced inside examples.
RSpec.describe "User" do
  include AccountsHelpers

  let(:email) { "player@example.com" }

  describe "creation" do
    it "persists a user with a valid e-mail and a conforming password" do
      user = User.create(pseudo: "Player", email: email, password: valid_password, password_confirmation: valid_password)

      expect(user).to be_persisted
    end

    it "stores encrypted_password as a bcrypt digest different from the password" do
      user = create_user

      expect(user.encrypted_password).to match(/\A\$2[aby]\$\d{2}\$/)
      expect(user.encrypted_password).not_to eq(valid_password)
    end

    it "stores the password in clear text in no column" do
      user = create_user
      raw_row = User.connection.select_one("SELECT * FROM users WHERE id = #{user.id.to_i}")

      expect(raw_row.values.map(&:to_s).grep(/#{Regexp.escape(valid_password)}/)).to be_empty
    end

    it "has no plain password column" do
      expect(User.column_names).not_to include("password")
    end

    it "rejects an invalid e-mail" do
      user = User.new(email: "not-an-email", password: valid_password)

      expect(user).not_to be_valid
      expect(user.errors).to include(:email)
    end

    it "rejects a blank e-mail" do
      user = User.new(email: "", password: valid_password)

      expect(user).not_to be_valid
      expect(user.errors).to include(:email)
    end

    it "rejects an e-mail already used" do
      create_user(email: email)
      duplicate = User.new(email: email, password: valid_password)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors).to include(:email)
    end

    it "rejects an e-mail already used with a different letter case" do
      create_user(email: email)
      duplicate = User.new(email: email.upcase, password: valid_password)

      expect(duplicate).not_to be_valid
    end

    it "rejects a password that is too short" do
      user = User.new(email: email, password: "abc", password_confirmation: "abc")

      expect(user).not_to be_valid
      expect(user.errors).to include(:password)
    end

    it "rejects a blank password" do
      user = User.new(email: email, password: "")

      expect(user).not_to be_valid
      expect(user.errors).to include(:password)
    end

    it "rejects a password confirmation that differs from the password" do
      user = User.new(email: email, password: valid_password, password_confirmation: "something else entirely")

      expect(user).not_to be_valid
      expect(user.errors).to include(:password_confirmation)
    end

    it "enforces e-mail uniqueness in the database even when validations are skipped" do
      create_user(email: email)
      duplicate = User.new(pseudo: "Other", readable_id: "#OTR-0001", email: email, password: valid_password)

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "forbids a null e-mail in the database" do
      expect(User.columns_hash.fetch("email").null).to be(false)
    end
  end

  # ADR-10 (settled part): six modules, lockable included; confirmable,
  # trackable, timeoutable and omniauthable stay out of V1.
  describe "Devise modules" do
    it "activates exactly the six V1 modules" do
      expect(User.devise_modules).to contain_exactly(
        :database_authenticatable, :registerable, :recoverable, :lockable, :rememberable, :validatable
      )
    end

    it "declares the module list explicitly in app/models/user.rb" do
      source = code_lines("app/models/user.rb").join

      expect(source).to match(/^\s*devise\s+:/)
      %w[database_authenticatable registerable recoverable lockable rememberable validatable].each do |mod|
        expect(source).to match(/:#{mod}\b/)
      end
    end

    %i[confirmable trackable timeoutable omniauthable].each do |mod|
      it "does not activate #{mod} (left out of V1)" do
        expect(User.devise_modules).not_to include(mod)
        expect(code_lines("app/models/user.rb").join).not_to match(/:#{mod}\b/)
      end
    end

    it "has the columns of the activated modules" do
      expect(User.column_names).to include(
        "email", "encrypted_password", "reset_password_token", "reset_password_sent_at", "remember_created_at",
        "failed_attempts", "locked_at"
      )
    end
  end
end
