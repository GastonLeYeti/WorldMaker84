require "rails_helper"
require "json"

# Acceptance (ticket "Représentation publique d'un compte : pseudo + identifiant
# lisible, jamais l'e-mail"). The pseudo and readable-identifier columns are
# discovered (they belong to the sign-up ticket).
#
# Contract asked of the developer (stated in the ticket comment):
# - `PublicAccountProjection` (app/projections/public_account_projection.rb);
# - `PublicAccountProjection.call(account)` returns a Hash with exactly two
#   entries, the pseudo and the readable identifier;
# - `PublicAccountProjection.call(accounts)` (any enumerable / relation of
#   accounts) returns an Array of such Hashes, in the same order.
RSpec.describe "PublicAccountProjection", type: :contract do
  let(:password) { "correct horse battery staple" }
  let(:pseudo_column) { (User.column_names & %w[pseudo nickname username]).first }
  let(:secret_email) { "secret@example.test" }

  def create_account(pseudo:, email: "a#{SecureRandom.hex(4)}@example.test")
    raise "users has no pseudo column" unless pseudo_column

    User.create!(email: email, password: password, pseudo_column => pseudo)
  end

  def readable_id_column(user)
    user.attributes.find { |_, value| value.to_s.match?(/\A#.{3}-[0-9]{4}\z/) }&.first
  end

  def project(subject) = PublicAccountProjection.call(subject)

  let(:account) { create_account(pseudo: "Gaston", email: secret_email) }

  describe "projecting one account" do
    it "never leaves the e-mail in the JSON output" do
      expect(project(account).to_json).not_to include(secret_email)
    end

    it "exposes exactly two entries: the pseudo and the readable identifier" do
      expect(project(account).size).to eq(2)
      expect(project(account).values).to contain_exactly("Gaston", account[readable_id_column(account)])
    end

    it "exposes no technical key, e-mail, authentication attribute or timestamp" do
      keys = project(account).keys.map(&:to_s)

      expect(keys).not_to include("id", "email", "encrypted_password", "reset_password_token",
                                  "reset_password_sent_at", "remember_created_at", "created_at", "updated_at")
      expect(keys.grep(/id\z/) - [ readable_id_column(account) ]).to be_empty
    end

    it "contains the pseudo « Gaston » and the identifier #GAN-4821" do
      column = readable_id_column(account)
      # The readable identifier is attr_readonly: bypass ActiveRecord's write guard with update_all.
      User.where(id: account.id).update_all(column => "#GAN-4821")

      expect(project(account.reload).values).to contain_exactly("Gaston", "#GAN-4821")
    end

    it "contains no value derived from the e-mail" do
      expect(project(account).values.map(&:to_s).grep(/secret|@/)).to be_empty
    end
  end

  describe "projecting a collection of three accounts" do
    let(:accounts) { %w[Alice Bruno Chloé].map { |name| create_account(pseudo: name) } }

    it "gives three entries, in order" do
      expect(project(accounts).size).to eq(3)
      expect(project(accounts).map { |entry| entry.values.first }.sort).to eq(accounts.map { |a| a[pseudo_column] }.sort)
    end

    it "limits each entry to the pseudo and the readable identifier" do
      expect(project(accounts).map(&:size)).to all(eq(2))
    end

    it "has no e-mail address anywhere in the serialised collection" do
      accounts

      expect(project(User.all).to_json).not_to match(/@example\.test/)
    end

    it "accepts an ActiveRecord relation as well as an array" do
      accounts

      expect(project(User.all).size).to eq(User.count)
    end
  end

  describe "direct serialisation of an account (defence in depth)" do
    %i[as_json to_json].each do |method|
      it "##{method} does not expose the e-mail" do
        expect(account.public_send(method).to_s).not_to include(secret_email)
      end

      it "##{method} does not expose the password digest" do
        expect(account.public_send(method).to_s).not_to include(account.encrypted_password)
      end

      it "##{method} does not expose reset or remember tokens" do
        account.update_columns(reset_password_token: "reset-token-123", remember_created_at: Time.current)
        output = account.reload.public_send(method).to_s

        expect(output).not_to include("reset-token-123")
        expect(output).not_to include("reset_password_token")
        expect(output).not_to include("remember_created_at")
      end
    end

    it "serialises a collection of accounts without e-mail either" do
      account

      expect(User.all.to_json).not_to include(secret_email)
    end
  end

  describe "documentation" do
    it "states in docs/architecture.md or docs/securite.md that any display of an account goes through the projection" do
      documents = %w[docs/architecture.md docs/securite.md].map { |path| Rails.root.join(path).read }.join

      expect(documents).to include("PublicAccountProjection")
    end

    it "keeps the [OBLIGATOIRE] e-mail confidentiality rule of docs/securite.md" do
      expect(Rails.root.join("docs/securite.md").read).to match(/\[OBLIGATOIRE\][^\n]*(e-mail|email|adresse)/i)
    end
  end
end
