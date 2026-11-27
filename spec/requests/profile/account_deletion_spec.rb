require "rails_helper"

# Acceptance (ticket "Suppression du compte depuis le Profil : anonymisation,
# refus si l'utilisateur mène une partie non fermée, identifiant lisible
# réservé"). See spec/support/account_deletion_helpers.rb for the contract.
RSpec.describe "Account deletion from the Profile", type: :request do
  include AccountsHelpers
  include AccountDeletionHelpers
  include ReadableIdHelpers

  let!(:gaston) { create(:user, pseudo: "Gaston", email: "gaston@example.test") }
  let!(:berthe) { create(:user, pseudo: "Berthe", email: "berthe@example.test") }

  before { User.where(id: gaston.id).update_all(readable_id: "#GAN-4821") }

  it "has a deletion form in the « Supprimer le compte » block of the Profile page" do
    expect { discover_deletion_form }.not_to raise_error
  end

  describe "criterion 1 — a forged request naming another account" do
    before { sign_in_user(gaston) }

    %w[id user_id user[id]].each do |forged_key|
      it "leaves account B strictly unchanged when #{forged_key} targets B, even with the word" do
        before = snapshot_of(berthe)

        delete_account(extra: { forged_key => berthe.id.to_s })

        expect(snapshot_of(berthe)).to eq(before)
        expect(anonymised?(gaston)).to be(true), "the signed-in account is the only one concerned"
      end
    end

    it "lets account B sign in afterwards" do
      delete_account(extra: { "user_id" => berthe.id.to_s })
      delete "/users/sign_out"
      sign_in_user(berthe)

      get profile_path_for_deletion
      expect(response).to have_http_status(:ok)
    end
  end

  describe "criterion 2 — anonymous visitor and missing CSRF token" do
    it "sends an anonymous visitor to sign-in and modifies no account" do
      form = discover_deletion_form
      before = [ snapshot_of(gaston), snapshot_of(berthe) ]

      public_send(form[:verb], form[:action], params: form[:hidden].merge(form[:field] => AccountDeletionHelpers::WORD))

      expect(response).to redirect_to("/users/sign_in")
      expect([ snapshot_of(gaston), snapshot_of(berthe) ]).to eq(before)
    end

    it "answers an anonymous JSON request with 401 and modifies nothing" do
      form = discover_deletion_form
      before = snapshot_of(gaston)

      public_send(form[:verb], form[:action], params: form[:hidden].merge(form[:field] => AccountDeletionHelpers::WORD),
                                              headers: { "ACCEPT" => "application/json" })

      expect(response).to have_http_status(:unauthorized)
      expect(snapshot_of(gaston)).to eq(before)
    end

    it "rejects a signed-in request without CSRF token and modifies nothing" do
      form = discover_deletion_form
      with_forgery_protection do
        token = csrf_token_from("/users/sign_in", action: "/users/sign_in")
        post "/users/sign_in", params: { authenticity_token: token, user: { email: gaston.email, password: AccountDeletionHelpers::PASSWORD } }
        before = snapshot_of(gaston)

        public_send(form[:verb], form[:action], params: form[:hidden].merge(form[:field] => AccountDeletionHelpers::WORD))

        expect(response).to have_http_status(:unprocessable_content)
        expect(snapshot_of(gaston)).to eq(before)
      end
    end

    it "accepts the request carrying the token of the page itself (control)" do
      discover_deletion_form
      with_forgery_protection do
        token = csrf_token_from("/users/sign_in", action: "/users/sign_in")
        post "/users/sign_in", params: { authenticity_token: token, user: { email: gaston.email, password: AccountDeletionHelpers::PASSWORD } }
        get profile_path_for_deletion
        expect(deletion_block).not_to be_nil
        form = deletion_block.css("form").find { |node| text_field_of(node) }
        page_token = form.at_css("input[name=authenticity_token]")["value"]

        delete_account(extra: { "authenticity_token" => page_token })

        expect(anonymised?(gaston)).to be(true)
      end
    end
  end

  describe "criterion 3 — a game master of an open party, forged request with the exact word" do
    before do
      lead_open_party(gaston)
      discover_deletion_form
      sign_in_user(gaston)
    end

    it "is refused, leaves the account strictly unchanged and shows a refusal message from fr.yml" do
      before = snapshot_of(gaston)

      delete_account

      expect(refused?).to be(true)
      expect(snapshot_of(gaston)).to eq(before)
      texts = alert_texts
      expect(texts).not_to be_empty
      expect(texts.join(" ")).to match(/ferm/i), "the reason invites the user to close the parties first"
      expect(locale_strings.any? { |value| value.length > 5 && texts.join(" ").include?(value) }).to be(true)
      expect(texts.join(" ")).not_to include("translation missing")
    end

    it "keeps the session open" do
      delete_account
      get profile_path_for_deletion

      expect(response).to have_http_status(:ok)
    end
  end

  describe "criterion 4 — a user leading no open party, forged request without the right word" do
    before do
      discover_deletion_form
      sign_in_user(gaston)
    end

    [ [ "no confirmation field", :omit ], [ "an empty field", "" ], [ "another word « oui »", "oui" ],
      [ "another word « supprime »", "supprime" ], [ "the word in capitals", "SUPPRIMER" ],
      [ "the word with spaces around", " supprimer " ] ].each do |label, value|
      it "refuses #{label}, keeps the session and leaves the row unchanged" do
        before = snapshot_of(gaston)

        delete_account(confirmation: value)

        expect(refused?).to be(true)
        expect(snapshot_of(gaston)).to eq(before)
        texts = alert_texts
        expect(locale_strings.any? { |text| text.length > 5 && texts.join(" ").include?(text) }).to be(true),
                                                                                                    "the error message comes from fr.yml"
        get profile_path_for_deletion
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "criterion 5 — the deletion block of the Profile page" do
    it "shows a game master of an open party the reason, without field nor activable action" do
      lead_open_party(gaston)
      sign_in_user(gaston)
      get profile_path_for_deletion
      block = deletion_block

      expect(block).not_to be_nil
      expect(block.text.squish).to match(/ferm/i)
      expect(locale_strings.any? { |value| value.length > 5 && block.text.squish.include?(value) }).to be(true)
      expect(block.css("input:not([type=hidden])")).to be_empty
      expect(block.css("button, input[type=submit]").reject { |node| node["disabled"] || node["aria-disabled"] == "true" }).to be_empty
    end

    it "gives the disabled action, when there is one, the reason as accessible name" do
      lead_open_party(gaston)
      sign_in_user(gaston)
      get profile_path_for_deletion

      expect(deletion_block).not_to be_nil
      deletion_block.css("button, input[type=submit]").each do |node|
        name = node["aria-label"].presence || node["aria-describedby"] && doc.at_css("##{node['aria-describedby']}")&.text
        expect(name.to_s.squish).to match(/ferm/i)
      end
    end

    it "offers a user leading no open party a labelled confirmation input and the button" do
      sign_in_user(gaston)
      get profile_path_for_deletion
      block = deletion_block
      expect(block).not_to be_nil
      input = block.css("input").find { |node| text_field_of(block.at_css("form")) == node }

      expect(input).not_to be_nil
      expect(input["id"]).to be_present
      label = block.at_css("label[for='#{input['id']}']")
      expect(label&.text.to_s.squish).not_to be_empty
      expect(locale_strings).to include(label.text.squish)
      expect(input["value"].to_s).to be_empty
      expect(block.css("button[type=submit], input[type=submit]").reject { |node| node["disabled"] }).not_to be_empty
      expect(block.text.squish).to match(/supprimer/i)
    end

    it "keeps « supprimer » as the expected word in fr.yml" do
      expect(locale_strings).to include(AccountDeletionHelpers::WORD)
    end

    it "does not repeat the sentence « Vos parties menées sont supprimées » of the mockup" do
      lead_open_party(gaston)
      sign_in_user(gaston)
      get profile_path_for_deletion

      expect(response.body).not_to match(/parties menées sont supprimées/i)
    end
  end

  describe "criterion 6 — deleting with the exact word" do
    before do
      discover_deletion_form
      sign_in_user(gaston, remember: true)
    end

    it "closes the session and invalidates the remember-me cookie" do
      expect(cookies["remember_user_token"]).to be_present
      delete_account

      expect(response.redirect?).to be(true)
      cookies.delete(Rails.application.config.session_options[:key])
      get profile_path_for_deletion
      expect(response).to redirect_to("/users/sign_in")
    end

    it "anonymises the row: pseudo « Compte supprimé », no column keeps the e-mail or the pseudo" do
      delete_account
      row = User.find(gaston.id)

      expect(row.pseudo).to eq("Compte supprimé")
      row.attributes.except("readable_id").each_value do |value|
        expect(value.to_s.downcase).not_to include("gaston")
      end
      expect(row.readable_id).to eq("#GAN-4821")
    end

    it "makes the old e-mail and password fail like an unknown address" do
      delete_account
      delete "/users/sign_out"
      follow_redirect! if response.redirect?

      post "/users/sign_in", params: { user: { email: "gaston@example.test", password: AccountDeletionHelpers::PASSWORD } }
      known = [ response.status, response.location, alert_texts ]
      post "/users/sign_in", params: { user: { email: "nobody@example.test", password: AccountDeletionHelpers::PASSWORD } }
      unknown = [ response.status, response.location, alert_texts ]

      expect(known).to eq(unknown)
      get profile_path_for_deletion
      expect(response).to redirect_to("/users/sign_in")
    end

    it "does not keep the old password usable on the anonymised row" do
      delete_account

      expect(User.find(gaston.id).valid_password?(AccountDeletionHelpers::PASSWORD)).to be(false)
    end
  end

  describe "criterion 7 — a player whose account is deleted, at another game master's table" do
    let!(:party) { create(:party, :ready, name: "Les Brumes d'Ys") }
    let!(:gm) { create(:user, pseudo: "Maitre", email: "gm@example.test") }

    before do
      create(:party_membership, :game_master, party: party, user: gm)
      create(:party_membership, :player, party: party, user: gaston)
      discover_deletion_form
      sign_in_user(gaston)
    end

    it "keeps the membership and leaves the party of the game master unchanged" do
      party_before = Party.find(party.id).attributes
      delete_account

      expect(PartyMembership.where(party_id: party.id, user_id: gaston.id).count).to eq(1)
      expect(Party.find(party.id).attributes).to eq(party_before)
    end

    it "shows « Compte supprimé » and no e-mail in the public representation" do
      delete_account
      projected = PublicAccountProjection.call(User.find(gaston.id))

      expect(projected[:pseudo]).to eq("Compte supprimé")
      expect(projected.values.join(" ")).not_to include("gaston@example.test")
      expect(projected.keys).not_to include(:email)
    end

    it "shows « Compte supprimé » in the game master tab of the party" do
      delete_account
      delete "/users/sign_out"
      sign_in_user(gm)
      get "/parties/#{party.id}/partie-mj"

      expect(response.body).to include("Compte supprimé")
      expect(response.body).not_to include("Gaston")
      expect(response.body).not_to include("gaston@example.test")
    end
  end

  describe "criterion 8 — the readable identifier stays reserved" do
    it "gives a newcomer another identifier than #GAN-4821 when the draw is forced to 4821 first" do
      discover_deletion_form
      sign_in_user(gaston)
      delete_account
      delete "/users/sign_out"

      allow(Kernel).to receive(:rand).and_call_original
      allow(Kernel).to receive(:rand).with(10_000).and_return(4821, 1234)
      newcomer = register(pseudo: "Éloïse")

      expect(newcomer.readable_id).not_to eq("#GAN-4821")
      expect(newcomer.readable_id).to match(/\A#GAN-\d{4}\z/)
      expect(User.find(gaston.id).readable_id).to eq("#GAN-4821")
    end
  end

  describe "criterion 9 — Devise's default DELETE /users" do
    before { sign_in_user(gaston) }

    [ [ "without word nor password", {} ], [ "with the password only", { current_password: AccountDeletionHelpers::PASSWORD } ] ].each do |label, user_params|
      it "never deletes nor anonymises the account #{label}" do
        before = snapshot_of(gaston)

        delete "/users", params: { user: user_params }

        expect(snapshot_of(gaston)).to eq(before)
      end
    end

    [ [ "with the word", {} ], [ "with the word and the password", { current_password: AccountDeletionHelpers::PASSWORD } ] ].each do |label, extra|
      it "either does not exist or anonymises the account (never a hard delete) #{label}" do
        before = snapshot_of(gaston)

        delete "/users", params: { user: { confirmation: AccountDeletionHelpers::WORD, deletion_confirmation: AccountDeletionHelpers::WORD }.merge(extra) }

        expect(User.exists?(gaston.id)).to be(true)
        expect(snapshot_of(gaston) == before || anonymised?(gaston)).to be(true)
      end
    end

    it "never deletes the account of a game master of an open party, whatever is sent" do
      lead_open_party(gaston)
      before = snapshot_of(gaston)

      delete "/users", params: { user: { confirmation: AccountDeletionHelpers::WORD, deletion_confirmation: AccountDeletionHelpers::WORD, current_password: AccountDeletionHelpers::PASSWORD } }

      expect(snapshot_of(gaston)).to eq(before)
    end
  end

  describe "criterion 10 — all led parties closed, still a player elsewhere" do
    let!(:other_party) { create(:party, :ready, name: "Table voisine") }
    let!(:other_gm) { create(:user) }

    before do
      lead_closed_party(gaston)
      create(:party_membership, :game_master, party: other_party, user: other_gm)
      create(:party_membership, :player, party: other_party, user: gaston)
      discover_deletion_form
      sign_in_user(gaston)
    end

    it "accepts the deletion and keeps the player membership" do
      delete_account

      expect(anonymised?(gaston)).to be(true)
      expect(PartyMembership.where(party_id: other_party.id, user_id: gaston.id).count).to eq(1)
      expect(Party.active_led_by(User.find(gaston.id))).to be_empty
    end

    it "keeps the closed party as it was" do
      closed = Party.closed.first
      delete_account

      expect(Party.find(closed.id).closed_at).to eq(closed.closed_at)
    end
  end

  describe "a user who is only a player" do
    it "is never blocked by the parties he plays in" do
      party = create(:party, :ready)
      create(:party_membership, :game_master, party: party, user: berthe)
      create(:party_membership, :player, party: party, user: gaston)
      discover_deletion_form
      sign_in_user(gaston)

      delete_account

      expect(anonymised?(gaston)).to be(true)
    end
  end
end
