require "rails_helper"

# Screen of the creation of a party, step « Joueurs »: a plain guest list, each
# identifier looked up by the server, nothing sent before nor at the creation.
RSpec.describe "Party creation screen: players step", type: :request do
  include_context "création de partie, étape Univers"
  include PartyGenerationJobHelpers

  let!(:brune) { create(:user, pseudo: "Brune") }
  let!(:cleo) { create(:user, pseudo: "Cléo") }

  around { |example| with_test_queue_adapter { with_forgery_protection { example.run } } }

  before { sign_in_with_token(gm_a) }

  def sign_in_with_token(user)
    get "/users/sign_in"
    token = response.body[/name="authenticity_token" value="([^"]+)"/, 1]
    post "/users/sign_in", params: { authenticity_token: token, user: { email: user.email, password: valid_password } }
  end

  # What the page does when the game master adds a person.
  def look_up(*accounts)
    accounts.each { |account| get "/account_lookup", params: { readable_id: account.readable_id }, headers: { "ACCEPT" => "application/json" } }
  end

  def open_players(*accounts, universe: far_west)
    open_creation(step: 2, universe_id: universe.id, invitee_ids: accounts.map(&:readable_id))
  end

  def listed = page_doc.css("ul.ds-list > li").map { |row| [ row["data-pseudo"], row["data-readable-id"] ] }

  def players = page_doc.at_css("[data-controller='party-guests']")

  def submit_calibration
    form = page_doc.at_css("form#party-calibration-form")
    ids = form.css("input[name='party[invitee_ids][]']").map { |input| input["value"] }
    fields = form_params(form, form).except("party[invitee_ids][]").merge("party[name]" => "Table")
    post form["action"], params: Rack::Utils.build_query(fields.merge("party[invitee_ids][]" => ids)),
                         headers: { "X-CSRF-Token" => page_doc.at_css("meta[name='csrf-token']")["content"] }
  end

  describe "criterion 1: nothing is sent" do
    it "says that the invitations leave from the Partie tab after the creation, and that the code comes later" do
      open_players

      expect(page_text).to include("depuis l'onglet Partie, après la création")
      expect(page_text).to include(I18n.t("parties.new.players.code_later"))
      expect(page_text).to include("0 / 10")
      expect(players["data-party-guests-lookup-url-value"]).to eq("/account_lookup")
    end

    it "creates no invitation while the list is prepared and carried to the last step" do
      expect do
        look_up(brune, cleo)
        open_players(brune, cleo)
        activate(page_doc, control_named(page_doc, "Continuer"))
      end.not_to change(PartyInvitation, :count)
      expect(page_doc.css("input[name='party[invitee_ids][]']").map { |input| input["value"] }).to eq([ brune.readable_id, cleo.readable_id ])
    end
  end

  describe "criterion 2: refusals" do
    it "gives the page the written reason of every refusal and a region that announces it" do
      open_players

      messages = JSON.parse(players["data-party-guests-messages-value"])
      expect(messages.values_at("unknown", "duplicate", "self", "full", "rate_limited", "failed")).to all(be_present)
      expect(messages.values.grep(/translation missing/i)).to be_empty
      expect(messages["unknown"]).to include("%{readable_id}")
      expect(page_doc.at_css("#party-guest-refusal")["role"]).to eq("alert")
      expect(page_doc.at_css("#party-guest")["aria-describedby"]).to include("party-guest-refusal")
      expect(players["data-party-guests-own-value"]).to eq(gm_a.readable_id)
    end

    it "shows « 10 / 10 » and the written reason when the list is full, and never an eleventh person" do
      accounts = Array.new(11) { |index| create(:user, pseudo: "Invité #{index}") }
      look_up(*accounts.first(10))
      Rails.cache.clear
      look_up(accounts.last)
      open_players(*accounts)

      expect(listed.size).to eq(10)
      expect(page_text).to include("10 / 10")
      expect(page_doc.at_css("[data-party-guests-target='full']").key?("hidden")).to be(false)
    end

    it "drops the game master, a deleted account and a repeated identifier from the address" do
      look_up(gm_a, brune, cleo)
      cleo.update_columns(deleted_at: Time.current)
      open_players(gm_a, brune, brune, cleo)

      expect(listed).to eq([ [ "Brune", brune.readable_id ] ])
    end
  end

  describe "criterion 3: pseudo and readable identifier only" do
    it "shows both for each guest and no e-mail address" do
      look_up(brune)
      open_players(brune)

      expect(listed).to eq([ [ "Brune", brune.readable_id ] ])
      expect(response.body).not_to include(brune.email)
    end

    it "names nobody this session has not looked up, at any step, whatever the address holds" do
      [ 1, 2, 3 ].each do |step|
        open_creation(step: step, universe_id: far_west.id, invitee_ids: [ brune.readable_id, "#ZZZ-0000", "<script>" ])

        expect(response.body).not_to include("Brune", brune.readable_id, "#ZZZ-0000", "&lt;script&gt;")
      end
    end

    it "ignores a guest list that is not a list" do
      [ { a: brune.readable_id }, brune.readable_id ].each do |forged|
        open_creation(step: 2, universe_id: far_west.id, invitee_ids: forged)

        expect(response).to have_http_status(:ok)
        expect(listed).to be_empty
      end
    end
  end

  describe "criterion 4: the list is kept" do
    it "survives the way back to « Univers », another choice of universe, and reaches the party" do
      look_up(brune, cleo)
      open_players(cleo)
      activate(page_doc, control_named(page_doc, "Retour"))
      expect(page_doc.css("form input[name='invitee_ids[]']").map { |input| input["value"] }).to eq([ cleo.readable_id ])

      activate(page_doc, control_named(page_doc, "Continuer"))
      expect(listed).to eq([ [ "Cléo", cleo.readable_id ] ])

      activate(page_doc, control_named(page_doc, "Continuer"))
      submit_calibration
      expect(Party.order(:id).last.prepared_invitee_accounts).to eq([ cleo ])
      expect(PartyInvitation.count).to eq(0)
    end

    it "creates a party without a list when the step stays empty" do
      open_players
      activate(page_doc, control_named(page_doc, "Continuer"))

      expect { submit_calibration }.to change(Party, :count).by(1)
      expect(PartyPreparedInvitee.count).to eq(0)
    end
  end

  describe "criterion 5: accessibility" do
    it "labels the field and names each removal button after its person" do
      look_up(brune)
      open_players(brune)

      expect(page_doc.at_css("label[for='party-guest']").text.squish).to eq("Identifiant du joueur")
      expect(page_doc.at_css("ul.ds-list button")["aria-label"]).to eq("Retirer Brune")
      expect(page_doc.css("[style]")).to be_empty
    end
  end
end
