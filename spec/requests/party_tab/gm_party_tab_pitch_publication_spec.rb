require "rails_helper"

# Tests of the publication block of the pitch in the game master's party tab
# (the three states, the single control, the absence of any control for a
# player, the design system markup). The behaviour of the inline confirmation
# and of the live region is measured in a real browser (see the pull request).
RSpec.describe "Publication block of the pitch in the party tab", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyGenerationJobHelpers
  include PartyPitchHelpers
  include PitchPublicationHelpers

  let(:party) { ready_party(pitch: "Version A : une brume sur la lande") }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }

  around { |example| with_forgery_protection { with_test_queue_adapter { example.run } } }

  def gm_tab = TabRegistry.find(:party, :gm).path_for(party)

  def player_tab = TabRegistry.find(:party, :player).path_for(party)

  def doc = Nokogiri::HTML(response.body)

  def block = doc.at_css(".pitch-publication")

  def publication_forms = doc.css("form[action$='/pitch/publish']")

  def buttons_text(node) = node.css("button").map { |button| button.text.squish }

  def i18n(key, **) = I18n.t("pitch_publication.#{key}", **)

  describe "criterion 1: a player" do
    it "finds no control of publication in the page" do
      sign_in_through_form(player)
      get player_tab

      expect(response).to have_http_status(:ok)
      expect(publication_forms).to be_empty
      expect(response.body).not_to include("pitch/publish", "pitch-publish")
    end
  end

  describe "criterion 2: the game master, pitch never published" do
    before do
      sign_in_through_form(game_master)
      get gm_tab
    end

    it "says in text that the pitch is private and that the publication is final" do
      expect(block.text.squish).to include(i18n("never_published.badge"), i18n("never_published.text"))
    end

    it "offers one single POST form with a CSRF token and the « Publier » button" do
      expect(publication_forms.size).to eq(1)
      form = publication_forms.first
      expect(form["method"].to_s.downcase).to eq("post")
      expect(form.at_css("input[name=authenticity_token]")["value"]).to be_present
      expect(form.css("button").map { |b| b.text.squish }).to include(i18n("publish.button"), i18n("publish.confirm"))
    end

    it "keeps the confirmation, that restates the irreversibility, hidden until the first click" do
      confirm = block.at_css("[data-pitch-publish-target=confirm]")

      expect(confirm["hidden"]).not_to be_nil
      expect(confirm.text).to include(i18n("publish.warning"))
    end
  end

  describe "criterion 3: the game master, pitch published and up to date" do
    before do
      sign_in_through_form(game_master)
      post_pitch_publish(party)
      get gm_tab
    end

    it "says the players see it, with the publication date, and offers no control" do
      expect(block.text.squish).to include(i18n("up_to_date.badge"), i18n("published_on"))
      expect(block.at_css("time")["datetime"]).to eq(fresh(party).pitch_published_at.utc.iso8601)
      expect(publication_forms).to be_empty
      expect(block.css("button")).to be_empty
    end

    it "keeps an empty polite live region ready to announce the publication" do
      expect(block.at_css("[role=status]").text).to be_empty
    end
  end

  describe "criterion 4: the game master, draft modified since the publication" do
    before do
      sign_in_through_form(game_master)
      post_pitch_publish(party)
      patch_pitch(party, party: { pitch: "Version B : un dragon sous la colline" })
      get gm_tab
    end

    it "says the players still see the previous version and offers « Republier »" do
      expect(block.text.squish).to include(i18n("draft_differs.badge"), i18n("draft_differs.text"))
      expect(buttons_text(publication_forms.first)).to include(i18n("republish.button"))
      expect(buttons_text(block)).not_to include(i18n("publish.button"))
    end
  end

  describe "criterion 4 (end): in no state a control withdraws the publication" do
    it "offers no unpublish form and no « Rendre privé » control" do
      sign_in_through_form(game_master)
      [ nil, :publish, :edit ].each do |step|
        post_pitch_publish(party) if step == :publish
        patch_pitch(party, party: { pitch: "Autre version" }) if step == :edit
        get gm_tab

        expect(doc.css("form").map { |f| f["method"].to_s.downcase }).not_to include("delete")
        expect(doc.css("main button, main a").map { |node| node.text.squish }.join(" ")).not_to match(/privé|dépublier|retirer/i)
      end
    end
  end

  describe "criterion 5: design system and accessibility markup" do
    before do
      sign_in_through_form(game_master)
      get gm_tab
    end

    it "uses the design system components, with no inline style and the labels of fr.yml" do
      expect(block.css(".ds-chip")).not_to be_empty
      expect(block.css(".ds-button").size).to eq(3)
      expect(block.css("[style]")).to be_empty
      expect(buttons_text(block)).to include(i18n("publish.button"), i18n("cancel"))
    end

    it "carries the state in a text, never in the colour alone" do
      expect(block.at_css(".ds-chip").text.squish).to eq(i18n("never_published.badge"))
    end
  end
end
