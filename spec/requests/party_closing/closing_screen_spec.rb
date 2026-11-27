require "rails_helper"

# Acceptance (ticket "Écran : fermer la partie (popup avec ressaisie du nom) et
# onglet Archives"). The placement of the button and of the history is left to
# the developer: the specs discover them (see
# spec/support/party_closing_screen_helpers.rb for the contract).
RSpec.describe "Closing screen and Archives", type: :request do
  include AccountsHelpers
  include PartyClosingHelpers
  include PartyClosingScreenHelpers

  let(:gm) { create(:user) }
  let(:player) { create(:user) }

  describe "criterion 1 — the button does not exist in the HTML for those who may not close" do
    def expect_no_closing_screen_for(user, target)
      sign_in_member(user)
      pages = candidate_pages(target)
      expect(pages).not_to be_empty
      pages.each do |document|
        expect(triggers_in(document)).to be_empty
        expect(dialog_in(document)).to be_nil
        expect(document.css("input[name=name_confirmation]")).to be_empty
      end
    end

    it "is absent for a player of a ready party" do
      party = ready_party_named
      make_gm(create(:user), party)
      make_player(player, party)

      expect_no_closing_screen_for(player, party)
    end

    it "is absent for the game master of a party still generating" do
      party = create(:party, :generating, name: PartyClosingScreenHelpers::PARTY_NAME)
      make_gm(gm, party)

      expect_no_closing_screen_for(gm, party)
    end

    it "is absent for the game master of a party that is already closed" do
      party = ready_party_named
      make_gm(gm, party)
      close_now(party)

      expect_no_closing_screen_for(gm, party)
    end

    it "is present for the game master of a ready party (control)" do
      party = ready_party_named
      make_gm(gm, party)
      sign_in_member(gm)

      expect(candidate_pages(party).flat_map { |document| triggers_in(document) }).not_to be_empty
    end
  end

  describe "the confirmation popup of the game master of a ready party" do
    let!(:party) { ready_party_named }
    let(:dialog) { candidate_pages(party).filter_map { |document| dialog_in(document) }.first }

    before do
      make_gm(gm, party)
      sign_in_member(gm)
    end

    it "exists in the page, as a modal dialog with an accessible name" do
      expect(dialog).not_to be_nil
      expect(dialog.name == "dialog" || dialog["aria-modal"] == "true").to be(true)
      expect(accessible_name_of(dialog)).not_to be_empty
    end

    it "holds a real form posting to the closing route of this very party" do
      form = dialog&.at_css("form")

      expect(form).not_to be_nil
      expect(form["method"].to_s.downcase).to eq("post")
      expect(form["action"]).to eq(close_path(party))
    end

    it "asks for the name in a text input tied to its label" do
      input = dialog&.at_css("input[name=name_confirmation]")

      expect(input).not_to be_nil
      expect(input["type"].to_s).to be_in([ "", "text" ])
      expect(input["id"]).to be_present
      expect(dialog.at_css("label[for='#{input['id']}']")&.text.to_s.squish).not_to be_empty
      expect(input["value"].to_s).to be_empty, "the name must not be pre-filled"
    end

    it "offers a danger confirmation button and a cancel button" do
      expect(dialog&.at_css("form button.ds-button--danger[type=submit]")).not_to be_nil
      expect(dialog&.css("button[type=button]")&.map { |node| node.text.squish }).not_to be_empty
    end

    it "contains a live region ready to announce a refusal" do
      expect(dialog&.at_css("[role=alert], [role=status], [aria-live]")).not_to be_nil
    end

    it "explains that the closing is definitive, read-only and cuts the TV screens" do
      text = dialog&.text.to_s.squish

      expect(text).to match(/définitiv/i)
      expect(text).to match(/lecture seule/i)
      expect(text).to match(/TV/)
    end

    it "takes every text from fr.yml, with no inline style nor literal colour" do
      expect(dialog).not_to be_nil
      patterns = locale_patterns
      unknown = text_nodes_of(dialog).reject { |text| patterns.any? { |pattern| pattern.match?(text) } }
      markup = dialog.to_html

      expect(unknown).to be_empty, "texts absent from fr.yml: #{unknown.inspect}"
      expect(markup).not_to match(/\sstyle=/)
      expect(markup).not_to match(/#[0-9a-fA-F]{3,8}\b/)
    end
  end

  describe "criterion 2 — the server refuses an incomplete or empty name" do
    let!(:party) { ready_party_named }

    before do
      make_gm(gm, party)
      sign_in_member(gm)
    end

    [ [ "an incomplete name", "Les Brumes" ], [ "an empty name", "" ] ].each do |label, typed|
      it "refuses #{label} sent through the popup form, closes nothing and answers with the message of fr.yml" do
        form = candidate_pages(party).filter_map { |document| dialog_in(document) }.first&.at_css("form")
        expect(form).not_to be_nil

        post form["action"], params: { name_confirmation: typed }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include(I18n.t("parties.close.errors.name_mismatch"))
        expect(closed_at_of_party(party)).to be_nil
      end
    end
  end

  describe "criterion 3 — the exact name closes the party and archives it" do
    let!(:party) { ready_party_named }
    let!(:running) { create(:party, :ready, name: "Table en cours") }

    before do
      make_gm(gm, party)
      make_gm(gm, running)
      sign_in_member(gm)
    end

    it "closes the party through the popup form" do
      form = candidate_pages(party).filter_map { |document| dialog_in(document) }.first&.at_css("form")
      expect(form).not_to be_nil

      post form["action"], params: { name_confirmation: PartyClosingScreenHelpers::PARTY_NAME }

      expect(closed_at_of_party(party)).to be_present
    end

    it "moves the party from the parties in progress to the Archives of the game master" do
      form = candidate_pages(party).filter_map { |document| dialog_in(document) }.first&.at_css("form")
      expect(form).not_to be_nil
      post form["action"], params: { name_confirmation: PartyClosingScreenHelpers::PARTY_NAME }

      archives = find_archives_section
      expect(archives).not_to be_nil, "no « Archives » section on the dashboard nor on a page linked from it"
      expect(archives.text).to include(PartyClosingScreenHelpers::PARTY_NAME)
      expect(archives.text).not_to include("Table en cours")
      # Parse once: page_doc re-parses response.body, so removing a node from a fresh parse is lost.
      get DashboardController::PATH
      dashboard = page_doc
      archives_section(dashboard)&.remove
      expect(dashboard.at_css("main").text).not_to include(PartyClosingScreenHelpers::PARTY_NAME)
    end

    it "no longer offers the closing button once closed" do
      close_now(party)

      expect(candidate_pages(party).flat_map { |document| triggers_in(document) }).to be_empty
    end
  end

  describe "criterion 4 — the Archives of a user" do
    let(:user) { create(:user) }
    let!(:p1) { create(:party, :ready, name: "Archive P1") }
    let!(:p2) { create(:party, :ready, name: "En cours P2") }
    let!(:p3) { create(:party, :ready, name: "Etrangere P3") }

    before do
      [ p1, p2, p3 ].each { |party| make_gm(create(:user), party) }
      make_player(user, p1)
      make_player(user, p2)
      close_now(p1)
      close_now(p3)
      sign_in_member(user)
    end

    it "lists P1 only: neither the party in progress P2 nor the closed party P3 of which U is not a member" do
      section = find_archives_section

      expect(section).not_to be_nil, "no « Archives » section on the dashboard nor on a page linked from it"
      expect(section.text).to include("Archive P1")
      expect(section.text).not_to include("En cours P2")
      expect(section.text).not_to include("Etrangere P3")
    end

    it "offers no modification action on an archived party" do
      section = find_archives_section

      expect(section).not_to be_nil
      expect(section.css("form, button, input:not([type=hidden]), textarea, select")).to be_empty
    end

    it "lists the party of a game master in his own Archives as well" do
      closed_by_gm = create(:party, :ready, name: "Fermee par moi")
      make_gm(user, closed_by_gm)
      close_now(closed_by_gm)

      section = find_archives_section

      expect(section).not_to be_nil
      expect(section.text).to include("Fermee par moi")
    end

    it "takes the texts of the section from fr.yml, with no inline style nor literal colour" do
      section = find_archives_section
      expect(section).not_to be_nil
      patterns = locale_patterns
      names = [ "Archive P1" ]
      unknown = text_nodes_of(section).reject { |text| names.include?(text) || patterns.any? { |pattern| pattern.match?(text) } }

      expect(unknown).to be_empty, "texts absent from fr.yml: #{unknown.inspect}"
      expect(section.to_html).not_to match(/\sstyle=/)
      expect(section.to_html).not_to match(/#[0-9a-fA-F]{3,8}\b/)
    end
  end
end
