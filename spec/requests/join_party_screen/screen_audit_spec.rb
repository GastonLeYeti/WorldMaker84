require "rails_helper"

# Acceptance specs for Trello lTY5i8LM (screen "Rejoindre une partie"),
# criterion 5: planche "Rejoindre" (docs/parcours-et-ecrans.md, Parcours 2),
# design system components only, texts from fr.yml, real interactive
# elements with an accessible name.
# Not automatable here (manual audit of the reviewer / the client): 44 px targets,
# 4.5:1 contrast, visible focus ring and focus order.
# Gaps of the planche left out on purpose (docs/securite.md prevails): the
# « Vérifier » step with its « Partie trouvée » preview and the « lien
# complet » would reveal a party before joining or put the code in a URL.
# Contract: spec/support/join_party_screen_helpers.rb.
RSpec.describe "Join party screen: audit", type: :request do
  include_context "écran Rejoindre une partie"

  let!(:to_brume) { invite(brume, player, kaelen) }

  before { sign_in_through_form(player) }

  def data_values
    ids = [ kaelen.readable_id, player.readable_id ].flat_map { |id| [ id, id.tr("-", "‑") ] }
    [ brume.name, brume.universe.name, kaelen.pseudo, player.pseudo, *ids.map { |id| "##{id}" }, *ids ]
  end

  def audited_doc
    open_join_screen
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML5(response.body)
  end

  def apostrophes(text) = text.tr("’", "'")

  def in_locales?(label) = locale_values.any? { |value| apostrophes(value).include?(apostrophes(label)) }

  describe "criterion 5: conformity with the planche « Rejoindre une partie »" do
    it "has a single level-one heading « Rejoindre une partie »" do
      expect(audited_doc.css("h1").map { |node| plain_text(node) }).to eq([ "Rejoindre une partie" ])
    end

    it "shows the labels of the planche, each one present in fr.yml" do
      text = apostrophes(plain_text(audited_doc))

      [ "Rejoindre une partie", "J’ai un code", "Code de partie", "Invitations reçues", "Vos parties" ].each do |label|
        expect(text).to include(apostrophes(label))
        expect(in_locales?(label)).to be(true), "« #{label} » is not in fr.yml"
      end
    end

    it "ties the code field to its label « Code de partie »" do
      doc = audited_doc

      expect(accessible_name(doc, code_input(doc))).to eq("Code de partie")
    end

    it "links « Vos parties » back to the dashboard" do
      link = audited_doc.css("a[href]").find { |node| plain_text(node).include?("Vos parties") }

      expect(link).not_to be_nil
      expect(URI(link["href"]).path).to eq(DashboardController::PATH)
    end

    it "is reached from the « Rejoindre une partie » button of the dashboard" do
      get DashboardController::PATH
      link = Nokogiri::HTML5(response.body).css("main a[href]").find { |node| accessible_name(Nokogiri::HTML5(response.body), node).include?("Rejoindre une partie") }

      expect(link).not_to be_nil, "the dashboard has no link « Rejoindre une partie »"
      expect(URI(link["href"]).path).to eq(JoinPartyScreenHelpers::SCREEN_PATH)
    end
  end

  describe "criterion 5: design system components and texts of config/locales/fr.yml" do
    it "renders the code field with FieldComponent and every submit button with ButtonComponent" do
      doc = audited_doc

      expect(code_input(doc).ancestors(".ds-field")).not_to be_empty
      buttons = doc.at_css("main").css("form button, form input[type='submit']")
      expect(buttons).not_to be_empty
      buttons.each { |button| expect(button["class"].to_s.split).to include("ds-button"), button.to_html[0, 100] }
    end

    it "uses no inline style nor literal colour in the page" do
      html = audited_doc.at_css("main").to_html

      expect(html).not_to match(/\sstyle=/)
      expect(html).not_to match(/#[0-9a-fA-F]{3,8}\b|(?:rgb|hsl)a?\(/)
    end

    it "takes every text of the page from fr.yml (data and numbers aside)" do
      unknown = unlocalized_texts(audited_doc.at_css("main"), data_values)

      expect(unknown).to be_empty, "texts absent from fr.yml: #{unknown.inspect}"
    end

    it "takes the texts of a refusal from fr.yml too" do
      submit_code("ZZZZ9999QQQQ")
      main = landed_doc.at_css("main")

      expect(main).not_to be_nil, "the refusal is not a page of the screen"
      unknown = unlocalized_texts(main, data_values + [ "ZZZZ9999QQQQ" ])

      expect(unknown).to be_empty, "texts absent from fr.yml: #{unknown.inspect}"
    end
  end

  describe "criterion 5: real interactive elements with an accessible name" do
    it "gives an accessible name to every link, button and field of the page" do
      doc = audited_doc
      nameless = interactive_nodes(doc).select { |node| accessible_name(doc, node).blank? }

      expect(nameless.map { |node| node.to_html[0, 100] }).to be_empty
    end

    it "uses no fake control: no onclick, no positive tabindex, no role=button on a non-button, no link that posts" do
      doc = audited_doc

      expect(doc.css("[onclick]")).to be_empty
      expect(doc.css("[tabindex]").select { |node| node["tabindex"].to_i.positive? }).to be_empty
      expect(doc.css("[role='button']:not(button)")).to be_empty
      expect(doc.css("a[data-turbo-method], a[data-method]")).to be_empty
    end
  end
end
