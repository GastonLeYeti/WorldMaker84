require "rails_helper"

# Acceptance (ticket "Inscription avec pseudo + génération de l'identifiant
# lisible unique #XYZ-1234, figé"). Pseudo and identifier column names are
# discovered (see spec/support/readable_id_helpers.rb).
RSpec.describe "Sign-up with a pseudo and readable identifier", type: :request do
  include ReadableIdHelpers

  describe "the sign-up form" do
    it "asks for a pseudo next to e-mail and password" do
      expect(pseudo_field_name).not_to be_nil
    end
  end

  describe "a valid sign-up with the pseudo « Gaston »" do
    let!(:user) { register(pseudo: "Gaston") }

    it "creates the account" do
      expect(user).to be_persisted
    end

    it "gives it a readable identifier matching ^#GAN-[0-9]{4}$" do
      expect(readable_id_of(user)).to match(/\A#GAN-[0-9]{4}\z/)
    end

    it "stores the readable identifier in a column distinct from the primary key" do
      expect(readable_id_column(user)).not_to eq("id")
    end

    it "has a unique index on the readable identifier column" do
      column = readable_id_column(user)
      indexes = ActiveRecord::Base.connection.indexes(:users)

      expect(indexes.any? { |index| index.unique && index.columns == [ column ] }).to be(true)
    end
  end

  describe "a forged form carrying a chosen readable identifier" do
    it "creates the account with a generated identifier, never the submitted value" do
      probe = register(pseudo: "Probe")
      column = readable_id_column(probe)

      forged = register(pseudo: "Mallory", extra: { column => "#ADM-0001" })

      expect(forged).to be_persisted
      expect(readable_id_of(forged)).not_to eq("#ADM-0001")
      expect(readable_id_of(forged)).to match(/\A#MAY-[0-9]{4}\z/)
    end

    it "ignores a forged identifier sent as a top-level parameter too" do
      probe = register(pseudo: "Probe")
      column = readable_id_column(probe)
      field = pseudo_field_name
      email = "forged@example.com"

      delete "/users/sign_out"
      post "/users", params: { column => "#ADM-0001", user: { email: email, password: ReadableIdHelpers::PASSWORD, password_confirmation: ReadableIdHelpers::PASSWORD, field => "Mallory" } }

      expect(readable_id_of(User.find_by!(email: email))).not_to eq("#ADM-0001")
    end
  end

  describe "the identifier is frozen once generated" do
    let!(:user) { register(pseudo: "Gaston") }
    let(:original) { readable_id_of(user) }

    it "stays identical when the pseudo is changed afterwards" do
      column = readable_id_column(user)
      original
      pseudo_column = (user.attributes.keys - [ column ]).find { |name| user[name] == "Gaston" }

      user.update!(pseudo_column => "Zorro")

      expect(user.reload[column]).to eq(original)
    end

    it "refuses to overwrite the identifier, through the model" do
      column = readable_id_column(user)
      original

      begin
        user.update(column => "#ZZZ-0000")
      rescue ActiveRecord::ReadonlyAttributeError, ActiveRecord::RecordInvalid
        nil
      end

      expect(user.reload[column]).to eq(original)
    end
  end

  describe "a collision on the random draw" do
    it "lets a second account register with another identifier when the draw first yields a taken one" do
      pseudo_field_name
      Kernel.srand(42)
      first = register(pseudo: "Gaston", email: "first@example.com")
      Kernel.srand(42)
      second = register(pseudo: "Gaston", email: "second@example.com")

      expect(second).to be_persisted
      expect(readable_id_of(second)).to match(/\A#GAN-[0-9]{4}\z/)
      expect(readable_id_of(second)).not_to eq(readable_id_of(first))
    end

    it "draws reproducibly with a fixed seed (same seed, same first identifier)" do
      pseudo_field_name
      Kernel.srand(7)
      a = register(pseudo: "Gaston", email: "a@example.com")
      User.where(id: a.id).delete_all
      Kernel.srand(7)
      b = register(pseudo: "Gaston", email: "b@example.com")

      expect(readable_id_of(b)).to eq(readable_id_of(a))
    end
  end

  describe "uniqueness enforced by the database" do
    it "refuses, by direct SQL, to give two accounts the same identifier" do
      one = register(pseudo: "Gaston", email: "one@example.com")
      two = register(pseudo: "Zorro", email: "two@example.com")
      column = readable_id_column(one)
      connection = ActiveRecord::Base.connection

      expect do
        connection.execute("UPDATE users SET #{connection.quote_column_name(column)} = #{connection.quote(one[column])} WHERE id = #{two.id.to_i}")
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "limit-case pseudos always give a well-formed identifier" do
    {
      "a single letter" => "A",
      "two letters" => "Al",
      "digits only" => "42",
      "accented" => "Éloïse",
      "with a space" => "jean luc",
      "emoji only" => "🐉🔥🐲"
    }.each do |label, pseudo|
      it "for #{label} (#{pseudo})" do
        user = register(pseudo: pseudo)

        expect(user).to be_persisted
        expect(readable_id_of(user)).to match(ReadableIdHelpers::READABLE_ID_FORMAT)
      end
    end

    it "documents the normalisation rule in docs/comptes-utilisateurs.md" do
      section = Rails.root.join("docs/comptes-utilisateurs.md").read[/^## Inscription et identifiant lisible.*?(?=^## )/m].to_s

      expect(section).to match(/normalis/i)
      expect(section).to match(/accent/i)
      expect(section).to match(/emoji/i)
    end
  end

  describe "a sign-up without pseudo" do
    [ [ "absent", nil ], [ "made of spaces", "   " ], [ "empty", "" ] ].each do |label, pseudo|
      context "when the pseudo is #{label}" do
        def submit(pseudo)
          field = pseudo_field_name
          user = { email: "nopseudo@example.com", password: ReadableIdHelpers::PASSWORD, password_confirmation: ReadableIdHelpers::PASSWORD }
          user[field] = pseudo unless pseudo.nil?
          post "/users", params: { user: user }
        end

        it "creates no account" do
          pseudo_field_name

          expect { submit(pseudo) }.not_to change(User, :count)
        end

        it "shows the form again with an error on the pseudo, texts from config/locales/fr.yml" do
          submit(pseudo)
          field = pseudo_field_name

          expect(response).to have_http_status(:unprocessable_content)
          expect(Nokogiri::HTML(response.body).css("input[name='user[#{field}]']")).not_to be_empty
          expect(response.body).to include(I18n.t("errors.messages.blank"))
          expect(response.body).not_to include("translation missing")
          expect(I18n.t("activerecord.attributes.user.#{field}", default: "")).not_to be_empty
        end
      end
    end
  end
end
