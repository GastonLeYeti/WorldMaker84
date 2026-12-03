require "rails_helper"

# Acceptance (ticket "Écran : bouton « Annuler la partie » (partie en
# génération)"). The placement of the button is left to the developer: the
# specs discover it (see spec/support/party_cancel_screen_helpers.rb for the
# contract and for what is not automatable here).
RSpec.describe "Cancel button of a party being generated", type: :request do
  include AccountsHelpers
  include PartyCancelHelpers
  include PartyClosingScreenHelpers
  include PartyCancelScreenHelpers

  let(:gm) { create(:user) }
  let(:player) { create(:user) }

  describe "criterion 1 — the button does not exist in the HTML for those who may not cancel" do
    def expect_no_cancel_screen_for(user, target)
      sign_in_through_form(user)
      pages = candidate_pages(target)
      expect(pages).not_to be_empty
      pages.each do |document|
        expect(cancel_triggers_in(document)).to be_empty
        expect(cancel_forms_in(document)).to be_empty
        expect(cancel_dialog_in(document, target)).to be_nil
      end
    end

    it "is absent for a player (not game master) of a party being generated" do
      party = generating_party_named
      make_cancel_gm(create(:user), party)
      make_cancel_player(player, party)

      expect_no_cancel_screen_for(player, party)
    end

    it "is absent for the game master of a ready party" do
      party = create(:party, :ready, name: PartyCancelScreenHelpers::CANCELLED_NAME)
      make_cancel_gm(gm, party)

      expect_no_cancel_screen_for(gm, party)
    end

    it "is absent for the game master of a failed party" do
      party = create(:party, :failed, name: PartyCancelScreenHelpers::CANCELLED_NAME)
      make_cancel_gm(gm, party)

      expect_no_cancel_screen_for(gm, party)
    end

    it "is present for the game master of a party being generated (control)" do
      party = generating_party_named
      make_cancel_gm(gm, party)
      sign_in_through_form(gm)

      expect(candidate_pages(party).flat_map { |document| cancel_triggers_in(document) }).not_to be_empty
    end
  end

  describe "criterion 2 — the confirmation of the game master of a party being generated" do
    let!(:party) { generating_party_named }
    let(:dialog) { find_cancel_dialog(party) }

    before do
      make_cancel_gm(gm, party)
      make_cancel_player(player, party)
      sign_in_through_form(gm)
    end

    it "is opened by a trigger that sends no request by itself" do
      triggers = candidate_pages(party).flat_map { |document| cancel_triggers_in(document) }

      expect(triggers).not_to be_empty
      triggers.each do |trigger|
        expect(trigger.name).to eq("button")
        expect(trigger["type"]).to eq("button")
        expect(trigger.ancestors("form[action$='/cancel']")).to be_empty
      end
    end

    it "is a modal popup with an accessible name" do
      expect(dialog).not_to be_nil, "no popup holding a form posting to #{cancel_path(party)}"
      expect(dialog.name == "dialog" || dialog["aria-modal"] == "true").to be(true)
      expect(accessible_name_of(dialog)).not_to be_empty
    end

    it "can be dismissed by a button that sends nothing (type=button)" do
      expect(dialog).not_to be_nil
      expect(dialog.css("button[type=button]")).not_to be_empty
    end

    it "holds a real form posting to the cancellation route of this very party, with its authenticity token" do
      form = dialog&.at_css("form")

      expect(form).not_to be_nil
      expect(form["method"].to_s.downcase).to eq("post")
      expect(form["action"]).to eq(cancel_path(party))
    end

    it "carries an authenticity token that the server accepts when CSRF protection is on, as in production" do
      with_forgery_protection do
        form = find_cancel_dialog(party)&.at_css("form")
        token = form&.at_css("input[type=hidden][name=authenticity_token]")&.[]("value")
        expect(token).to be_present

        post form["action"], params: { authenticity_token: token }

        expect(party_exists?(party)).to be(false)
      end
    end

    it "does not ask to type the name of the party again (no field to fill)" do
      expect(dialog).not_to be_nil
      expect(dialog.css("input:not([type=hidden]), textarea, select")).to be_empty
    end

    it "validated, sends the cancellation, redirects to the dashboard where P no longer appears, and announces the success message of fr.yml" do
      form = dialog&.at_css("form")
      expect(form).not_to be_nil

      post form["action"], params: { authenticity_token: form.at_css("input[name=authenticity_token]")&.[]("value") }

      expect(party_exists?(party)).to be(false)
      expect(response).to redirect_to(DashboardController::PATH)
      follow_redirect!
      announced = page_doc.css("[role=status], [role=alert], [aria-live]").map { |node| node.text.squish }.join(" ")
      expect(announced).to include(I18n.t("parties.cancel.success", locale: :fr))
      expect(page_doc.at_css("main").text).not_to include(PartyCancelScreenHelpers::CANCELLED_NAME)
    end
  end

  describe "criterion 3 — the party became ready while the confirmation was open" do
    let!(:party) { generating_party_named }

    before do
      make_cancel_gm(gm, party)
      sign_in_through_form(gm)
    end

    # The popup form, read while the party was still being generated.
    def form_read_before_ready
      form = find_cancel_dialog(party)&.at_css("form")
      expect(form).not_to be_nil, "no popup holding a form posting to #{cancel_path(party)}"
      set_party_status(party, :ready)
      form
    end

    it "contains a live region ready to announce the refusal" do
      expect(find_cancel_dialog(party)&.at_css("[role=alert], [role=status], [aria-live]")).not_to be_nil
    end

    it "is refused with the message of fr.yml, without redirection, and P stays (HTML submission)" do
      form = form_read_before_ready

      post form["action"], params: { authenticity_token: form.at_css("input[name=authenticity_token]")&.[]("value") }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response).not_to be_redirect
      expect(response.body).to include(message)
      expect(party_exists?(party)).to be(true)
      expect(dashboard_main_text).to include(PartyCancelScreenHelpers::CANCELLED_NAME)
    end

    it "is refused with the message of fr.yml, without redirection, and P stays (script submission in JSON)" do
      form = form_read_before_ready

      post form["action"], headers: { "X-CSRF-Token" => form.at_css("input[name=authenticity_token]")&.[]("value"),
                                      "Accept" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(message)
      expect(party_exists?(party)).to be(true)
    end
  end

  describe "criterion 4 — design system and texts of the button and of its popup" do
    let!(:party) { generating_party_named }

    before do
      make_cancel_gm(gm, party)
      sign_in_through_form(gm)
    end

    it "makes the trigger the danger variant of the design system" do
      triggers = candidate_pages(party).flat_map { |document| cancel_triggers_in(document) }

      expect(triggers).not_to be_empty
      triggers.each { |trigger| expect(trigger["class"].to_s.split).to include("ds-button", "ds-button--danger") }
    end

    it "makes the confirmation button of the popup the danger variant" do
      expect(find_cancel_dialog(party)&.at_css("form button.ds-button--danger[type=submit]")).not_to be_nil
    end

    it "takes every text of the trigger and of the popup from fr.yml, with no inline style nor literal colour" do
      pages = candidate_pages(party)
      triggers = pages.flat_map { |document| cancel_triggers_in(document) }
      dialog = pages.filter_map { |document| cancel_dialog_in(document, party) }.first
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
      triggers = cancel_triggers_in(page_doc)

      triggers.each { |trigger| expect(trigger.ancestors("[data-party-section='sensitive_actions']")).not_to be_empty }
      expect(page_doc.css("[data-party-section='sensitive_actions'][hidden]").select { |node| node.at_css("form, button") }).to be_empty
    end
  end
end
