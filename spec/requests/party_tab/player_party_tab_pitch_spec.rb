require "rails_helper"

# Acceptance: the published version of the pitch on the player's Partie tab
# (nothing until it is published, escaped read-only text, draft never served).
RSpec.describe "Published pitch on the player party tab", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create_party("Table Brume") }
  let(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let(:stranger) { create_account(3) }

  before { [ game_master, player, stranger ] }

  def tab_path = TabRegistry.find(:party, :player).path_for(party)
  def sign_in(account) = sign_in_via_form(email: account.email)
  def doc = Nokogiri::HTML(response.body)

  def publish!(text, draft: text)
    party.update_columns(pitch: draft, published_pitch: text, pitch_published_at: Time.utc(2026, 12, 12, 10))
  end

  describe "a party whose pitch was never published" do
    it "shows no pitch block nor title, and nothing of the draft" do
      party.update_columns(pitch: "Brouillon secret du MJ")
      sign_in(player)
      get tab_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Brouillon secret du MJ")
      expect(doc.css("h1, h2, h3").map { |n| n.text.squish }).not_to include("Pitch")
      expect(doc.css("#party-tab-pitch-title")).to be_empty
    end
  end

  describe "a stranger to the party" do
    it "gets the not found page without the pitch" do
      publish!("Texte publié confidentiel")
      sign_in(stranger)
      get tab_path

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("Texte publié confidentiel")
    end
  end

  describe "a player of a party with a published pitch" do
    before do
      publish!("<b>Brume</b> & ombres\nDeuxième ligne", draft: "Nouvelle version")
      sign_in(player)
      get tab_path
    end

    it "shows a titled block with the escaped published text on two lines, read-only" do
      expect(response).to have_http_status(:ok)
      block = doc.at_css("section[aria-labelledby='party-tab-pitch-title'], [aria-labelledby='party-tab-pitch-title']")
      expect(block.at_css("h2#party-tab-pitch-title").text.squish).to eq(I18n.t("player_party_tabs.show.pitch.title"))
      text = block.at_css(".party-tab__pitch-published")
      expect(text.inner_html).to include("&lt;b&gt;Brume&lt;/b&gt; &amp; ombres\nDeuxième ligne")
      expect(doc.css(".party-tab__pitch-published b")).to be_empty
      expect(block.css("form, input, textarea, button, a")).to be_empty
    end

    it "never carries the draft modified since the publication" do
      expect(response.body).not_to include("Nouvelle version")
    end

    it "keeps a coherent heading hierarchy, no inline style and no literal colour" do
      expect(response.body).not_to match(/\sstyle=|#[0-9a-fA-F]{6}\b/)
      levels = doc.css("h1, h2, h3, h4, h5, h6").map { |n| n.name[1].to_i }
      expect(levels.count(1)).to eq(1)
      levels.each_cons(2) { |a, b| expect(b - a).to be <= 1 }
    end
  end

  describe "a published version without text" do
    it "shows no block" do
      party.update_columns(pitch: "x", published_pitch: "", pitch_published_at: Time.current)
      sign_in(player)
      get tab_path

      expect(doc.css("#party-tab-pitch-title")).to be_empty
    end
  end

  describe "the game master" do
    it "is redirected to the Partie tab of the game master" do
      publish!("Texte publié")
      sign_in(game_master)
      get tab_path

      expect(response).to redirect_to(TabRegistry.find(:party, :gm).path_for(party))
    end
  end
end
