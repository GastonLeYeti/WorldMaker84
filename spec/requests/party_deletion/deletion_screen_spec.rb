require "rails_helper"

# Acceptance (ticket "Écran : bouton « Supprimer la partie » (partie en
# échec)"). The placement of the button is left to the developer: the specs
# discover it (see spec/support/party_delete_screen_helpers.rb for the contract
# and for what is not automatable here).
RSpec.describe "Delete button of a failed party", type: :request do
  include AccountsHelpers
  include PartyDeletionHelpers
  include PartyClosingScreenHelpers
  include PartyDeleteScreenHelpers

  let(:gm) { create(:user) }
  let(:player) { create(:user) }

  describe "criterion 1 — the button does not exist in the HTML for a player of a failed party, nor for the game master of a ready or generating party" do
    def expect_no_delete_screen_for(user, target)
      sign_in_through_form(user)
      pages = candidate_pages(target)
      expect(pages).not_to be_empty
      pages.each do |document|
        expect(delete_triggers_in(document)).to be_empty
        expect(delete_forms_in(document)).to be_empty
        expect(delete_dialog_in(document, target)).to be_nil
      end
    end

    it "is absent for a player (not game master) of a failed party" do
      party = failed_party_named
      make_delete_gm(create(:user), party)
      make_delete_player(player, party)

      expect_no_delete_screen_for(player, party)
    end

    it "is absent for the game master of a ready party" do
      party = create(:party, :ready, name: PartyDeleteScreenHelpers::DELETED_NAME)
      make_delete_gm(gm, party)

      expect_no_delete_screen_for(gm, party)
    end

    it "is absent for the game master of a party being generated" do
      party = create(:party, :generating, name: PartyDeleteScreenHelpers::DELETED_NAME)
      make_delete_gm(gm, party)

      expect_no_delete_screen_for(gm, party)
    end

    it "is present for the game master of a failed party (control)" do
      party = failed_party_named
      make_delete_gm(gm, party)
      sign_in_through_form(gm)

      expect(candidate_pages(party).flat_map { |document| delete_triggers_in(document) }).not_to be_empty
    end
  end

  describe "criterion 2 — dismissing the confirmation sends nothing; validating it deletes, redirects to the dashboard and announces the success" do
    let!(:party) { failed_party_named }
    let(:dialog) { find_delete_dialog(party) }

    before do
      make_delete_gm(gm, party)
      make_delete_player(player, party)
      sign_in_through_form(gm)
    end

    it "is opened by a trigger that sends no request by itself" do
      triggers = candidate_pages(party).flat_map { |document| delete_triggers_in(document) }

      expect(triggers).not_to be_empty
      triggers.each do |trigger|
        expect(trigger.name).to eq("button")
        expect(trigger["type"]).to eq("button")
        expect(trigger.ancestors("form[action$='/delete']")).to be_empty
      end
    end

    it "is a modal popup with an accessible name" do
      expect(dialog).not_to be_nil, "no popup holding a form posting to #{delete_path(party)}"
      expect(dialog.name == "dialog" || dialog["aria-modal"] == "true").to be(true)
      expect(accessible_name_of(dialog)).not_to be_empty
    end

    it "can be dismissed by a button that sends nothing (type=button), and P stays displayed" do
      expect(dialog).not_to be_nil
      expect(dialog.css("button[type=button]")).not_to be_empty
      expect(party_exists?(party)).to be(true)
      expect(dashboard_main_text).to include(PartyDeleteScreenHelpers::DELETED_NAME)
    end

    it "holds a real form posting to the deletion route of this very party" do
      form = dialog&.at_css("form")

      expect(form).not_to be_nil
      expect(form["method"].to_s.downcase).to eq("post")
      expect(form["action"]).to eq(delete_path(party))
    end

    it "carries an authenticity token that the server accepts when CSRF protection is on, as in production" do
      with_forgery_protection do
        form = find_delete_dialog(party)&.at_css("form")
        token = form && token_of(form)
        expect(token).to be_present

        post form["action"], params: { authenticity_token: token }

        expect(party_exists?(party)).to be(false)
      end
    end

    it "validated, sends the deletion, redirects to the dashboard where P appears neither in progress nor in the archives, and announces the success message of fr.yml" do
      form = dialog&.at_css("form")
      expect(form).not_to be_nil

      post form["action"], params: { authenticity_token: token_of(form) }

      expect(party_exists?(party)).to be(false)
      expect(response).to redirect_to(DashboardController::PATH)
      follow_redirect!
      announced = page_doc.css("[role=status], [role=alert], [aria-live]").map { |node| node.text.squish }.join(" ")
      expect(announced).to include(I18n.t("parties.delete.success", locale: :fr))
      expect(page_doc.at_css("main").text).not_to include(PartyDeleteScreenHelpers::DELETED_NAME)
    end
  end

  describe "criterion 3 — the confirmation text says the deletion is definitive and that no archive is kept, without asking for the name" do
    let!(:party) { failed_party_named }
    let(:dialog) { find_delete_dialog(party) }

    before do
      make_delete_gm(gm, party)
      sign_in_through_form(gm)
    end

    it "says that the deletion is definitive and that no archive is kept" do
      expect(dialog).not_to be_nil, "no popup holding a form posting to #{delete_path(party)}"
      text = dialog.text.squish

      expect(text).to match(/définiti/i)
      expect(text).to match(/archive/i)
    end

    it "takes that text from fr.yml, under parties.delete" do
      expect(dialog).not_to be_nil
      patterns = locale_patterns(I18n.t("parties.delete", locale: :fr))
      from_delete_keys = text_nodes_of(dialog).select { |text| patterns.any? { |pattern| pattern.match?(text) } }

      expect(from_delete_keys).to include(match(/définiti/i))
      expect(from_delete_keys).to include(match(/archive/i))
    end

    it "does not ask to type the name of the party again (no field to fill)" do
      expect(dialog).not_to be_nil
      expect(dialog.css("input:not([type=hidden]), textarea, select")).to be_empty
    end
  end

  describe "criterion 4 — a deletion refused by the server shows and announces the message of fr.yml, P stays and nothing redirects" do
    let!(:party) { failed_party_named }

    before do
      make_delete_gm(gm, party)
      sign_in_through_form(gm)
    end

    # The popup form, read while the party was still failed; the server then
    # refuses it because the party is no longer failed.
    def form_read_before_refusal
      form = find_delete_dialog(party)&.at_css("form")
      expect(form).not_to be_nil, "no popup holding a form posting to #{delete_path(party)}"
      set_deleted_party_status(party, :ready)
      form
    end

    it "contains a live region ready to announce the refusal" do
      expect(find_delete_dialog(party)&.at_css("[role=alert], [role=status], [aria-live]")).not_to be_nil
    end

    it "is refused with the message of fr.yml, without redirection, and P stays (HTML submission)" do
      form = form_read_before_refusal

      post form["action"], params: { authenticity_token: token_of(form) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response).not_to be_redirect
      expect(response.body).to include(message)
      expect(party_exists?(party)).to be(true)
      expect(dashboard_main_text).to include(PartyDeleteScreenHelpers::DELETED_NAME)
    end

    it "is refused with the message of fr.yml, without redirection, and P stays (script submission in JSON)" do
      form = form_read_before_refusal

      post form["action"], headers: { "X-CSRF-Token" => token_of(form), "Accept" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(message)
      expect(party_exists?(party)).to be(true)
    end
  end

  describe "criterion 5 — design system and texts of the button, of its popup and of its messages" do
    let!(:party) { failed_party_named }

    before do
      make_delete_gm(gm, party)
      sign_in_through_form(gm)
    end

    it "makes the trigger the danger variant of the design system" do
      triggers = candidate_pages(party).flat_map { |document| delete_triggers_in(document) }

      expect(triggers).not_to be_empty
      triggers.each { |trigger| expect(trigger["class"].to_s.split).to include("ds-button", "ds-button--danger") }
    end

    it "makes the confirmation button of the popup the danger variant" do
      expect(find_delete_dialog(party)&.at_css("form button.ds-button--danger[type=submit]")).not_to be_nil
    end

    it "takes every text of the trigger and of the popup from fr.yml, with no inline style nor literal colour" do
      pages = candidate_pages(party)
      triggers = pages.flat_map { |document| delete_triggers_in(document) }
      dialog = pages.filter_map { |document| delete_dialog_in(document, party) }.first
      expect(dialog).not_to be_nil
      expect(triggers).not_to be_empty

      patterns = locale_patterns
      nodes = triggers + [ dialog ]
      unknown = nodes.flat_map { |node| text_nodes_of(node) }.reject { |text| patterns.any? { |pattern| pattern.match?(text) } }
      markup = nodes.map(&:to_html).join

      expect(unknown).to be_empty, "texts absent from fr.yml: #{unknown.inspect}"
      expect(markup).not_to match(/\sstyle=/)
      expect(markup).not_to match(/#[0-9a-fA-F]{3,8}\b/)
    end

    it "lives in the sensitive actions section when it is placed in the game master tab" do
      get TabRegistry.find(:party, :gm).path_for(party)
      triggers = delete_triggers_in(page_doc)

      triggers.each { |trigger| expect(trigger.ancestors("[data-party-section='sensitive_actions']")).not_to be_empty }
      expect(page_doc.css("[data-party-section='sensitive_actions'][hidden]").select { |node| node.at_css("form, button") }).to be_empty
    end
  end
end
