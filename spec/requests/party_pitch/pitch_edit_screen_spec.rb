require "rails_helper"

# Acceptance (Trello LFQK3WKP: "Écran : modifier le Pitch après création (accès
# depuis l'onglet Partie du MJ, page d'édition habillée, sans régénération)").
#
# Contract asked of the developer, on top of the one of the Pitch ticket
# (spec/support/party_pitch_helpers.rb):
# - the game master's party tab (TabRegistry.find(:party, :gm)) holds exactly
#   one access to the pitch edition: a link (`a[href]`) or a GET form
#   (`form[action]`) targeting `/parties/:party_id/pitch/edit`; its place is the
#   developer's choice (justified in the PR);
# - the player's party tab holds no access at all;
# - the edit page holds a link back to the game master's party tab and the
#   mention of the Création 3 board « Modifiable ensuite, sans relancer la
#   génération. », taken from config/locales/fr.yml.
# Not automatable here: contrast (4.5:1), 44 px targets, comparison with the
# Création 3 board, justification of the place in the PR (see the Trello
# ticket comment).
RSpec.describe "Pitch edition screen reached from the game master's party tab", type: :request do
  include AccountsHelpers
  include ActiveJob::TestHelper
  include PartyMembershipHelpers
  include PartyGenerationJobHelpers
  include PartyPitchHelpers

  let(:party) { ready_party(pitch: "Sous Ombrelieu, les galeries <b>se rouvrent</b> & la Neuvième Porte") }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }

  let(:edit_path) { "#{pitch_path(party)}/edit" }
  let(:mention) { /modifiable ensuite, sans relancer la génération/i }

  around { |example| with_forgery_protection { with_test_queue_adapter { example.run } } }

  def doc = Nokogiri::HTML(response.body)

  def gm_tab_path = TabRegistry.find(:party, :gm).path_for(party)

  def player_tab_path = TabRegistry.find(:party, :player).path_for(party)

  # Every link or form of the page body that targets the pitch (edit page or update).
  def pitch_controls(page)
    page.css("a[href], form[action]").select do |node|
      target = node["href"] || node["action"]
      path = URI.parse(target).path.to_s
      # The publication control (its own ticket, own spec) is not an access to the edition.
      path.start_with?(pitch_path(party)) && path != "#{pitch_path(party)}/publish"
    end
  end

  def flat_translations
    flatten = ->(node) { node.is_a?(Hash) ? node.values.flat_map(&flatten) : [ node ] }
    flatten.call(YAML.load_file(Rails.root.join("config/locales/fr.yml"))["fr"])
  end

  def textarea = doc.at_css("textarea[name='party[pitch]']")

  # Value of the pitch field as a browser reads it: the HTML5 parser drops the
  # single line break that may follow the opening tag.
  def textarea_value = Nokogiri::HTML5(response.body).at_css("textarea[name='party[pitch]']")&.text

  describe "criterion 1: given a player of the table, when they open their party tab, then the " \
           "pitch edition URL, then their tab holds no link nor button to the pitch edition, " \
           "and the edit page answers 404" do
    before { sign_in_through_form(player) }

    it "shows no link, button or form towards the pitch in the player's party tab" do
      get player_tab_path

      expect(response).to have_http_status(:ok)
      expect(pitch_controls(doc)).to be_empty
      expect(response.body).not_to include(pitch_path(party))
    end

    it "answers 404 to the player on the edit page, without the pitch" do
      get edit_path

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("Ombrelieu")
    end

    it "answers 404 to a player of the table who is game master of another table" do
      other = create(:party, :ready, name: "Table Q")
      create(:party_membership, :game_master, party: other, user: player)

      get edit_path

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "criterion 2: given the game master on the party tab of their table, when they follow " \
           "the access to the pitch edition, then they reach the edit page, the multiline field " \
           "holds the current pitch (escaped), and the party tab holds no other new link" do
    before { sign_in_through_form(game_master) }

    it "offers exactly one access to the pitch edition in the game master's party tab" do
      get gm_tab_path

      targets = pitch_controls(doc).map { |node| URI.parse(node["href"] || node["action"]).path }
      expect(targets).to eq([ edit_path ])
    end

    it "uses a GET access (no update of the pitch from the party tab)" do
      get gm_tab_path

      form = pitch_controls(doc).find { |node| node.name == "form" }
      expect(form["method"].to_s.downcase).to eq("get") if form
      expect(doc.css("input[name=_method]").map { |node| node.ancestors("form").first&.[]("action") })
        .not_to include(pitch_path(party))
    end

    it "gives the access an accessible name taken from config/locales/fr.yml" do
      get gm_tab_path

      access = pitch_controls(doc).first
      expect(access).not_to be_nil
      control = access.name == "form" ? access.at_css("button, input[type=submit]") : access
      name = control["aria-label"].to_s.strip.presence || control.text.squish.presence || control["value"].to_s.strip
      expect(name).to be_present
      expect(flat_translations).to include(name)
    end

    it "leads to the edit page, whose multiline field holds the current pitch, escaped" do
      get gm_tab_path
      access = pitch_controls(doc).first
      expect(access).not_to be_nil

      get URI.parse(access["href"] || access["action"]).path

      expect(response).to have_http_status(:ok)
      expect(textarea).not_to be_nil
      expect(textarea_value).to eq(pitch_of(party))
      expect(textarea.css("b")).to be_empty
      expect(response.body).to include("&lt;b&gt;se rouvrent&lt;/b&gt; &amp; la Neuvième Porte")
    end
  end

  describe "criterion 3: given the game master on the edit page, when they replace the pitch then " \
           "save, then a confirmation is shown and announced, the pitch read back is the new text, " \
           "no generation job is enqueued and the Bible is unchanged" do
    before { sign_in_through_form(game_master) }

    it "announces the confirmation in a status region, reads back the new pitch, enqueues nothing" do
      before = untouched_attributes(party)

      expect do
        patch_pitch(party, party: { pitch: "Un village isolé, envahi de zombies" })
        follow_redirect!
        perform_enqueued_jobs
      end.not_to have_enqueued_job

      announced = doc.css("[role=status], [aria-live=polite], [aria-live=assertive]").map { |node| node.text.squish }
      expect(announced).to include(I18n.t("parties.pitch.success", locale: :fr))
      expect(textarea_value).to eq("Un village isolé, envahi de zombies")
      expect(pitch_of(party)).to eq("Un village isolé, envahi de zombies")
      expect(untouched_attributes(party)).to eq(before)
    end

    it "offers a way back to the game master's party tab on the edit page" do
      get edit_path

      back = doc.css("a[href]").select { |node| URI.parse(node["href"]).path == gm_tab_path }
      back = back.reject { |node| node.ancestors("nav").any? }
      expect(back).not_to be_empty, "no link back to #{gm_tab_path} outside the tab rail"
      expect(back.first.text.squish.presence || back.first["aria-label"]).to be_present
    end
  end

  describe "criterion 4: given the game master, when they save an empty pitch, then a pitch beyond " \
           "the technical bound, then the empty pitch is accepted; the too long one is refused with " \
           "an error written near the field, linked to it (aria-describedby), the typed text kept" do
    before { sign_in_through_form(game_master) }

    it "accepts an empty pitch" do
      patch_pitch(party, party: { pitch: "" })

      expect(response).to be_redirect
      expect(pitch_of(party).to_s).to eq("")
    end

    it "refuses a too long pitch with an error linked to the field and keeps the typed text in it" do
      typed = "b" * (Party::PITCH_MAX_LENGTH + 1)

      patch_pitch(party, party: { pitch: typed })

      expect(response).to have_http_status(:unprocessable_content)
      described = textarea["aria-describedby"].to_s.split
      messages = described.map { |id| doc.at_css("##{id}")&.text.to_s.squish }
      expect(messages).to include(message)
      expect(textarea["aria-invalid"]).to eq("true")
      expect(textarea_value).to eq(typed)
      expect(pitch_of(party)).to eq(party.pitch)
    end

    it "writes the error next to the field (in the same field block, not only in a page banner)" do
      patch_pitch(party, party: { pitch: "b" * (Party::PITCH_MAX_LENGTH + 1) })

      block = textarea.ancestors(".ds-field").first || textarea.parent
      expect(block.text.squish).to include(message)
    end
  end

  describe "criterion 5: the edit page and the access in the party tab follow the Création 3 " \
           "board, the locales, the design system and the accessibility rules" do
    before { sign_in_through_form(game_master) }

    it "shows the mention « Modifiable ensuite, sans relancer la génération » taken from fr.yml" do
      get edit_path

      expect(doc.at_css("main").text.squish).to match(mention)
      expect(flat_translations.grep(String).any? { |text| text.match?(mention) }).to be(true)
    end

    it "announces the mention with the field (aria-describedby)" do
      get edit_path

      described = textarea["aria-describedby"].to_s.split.map { |id| doc.at_css("##{id}")&.text.to_s.squish }
      expect(described.join(" ")).to match(mention)
    end

    it "links the textarea to its label" do
      get edit_path

      expect(textarea["id"]).to be_present
      label = doc.at_css("label[for='#{textarea['id']}']")
      expect(label&.text.to_s.squish).to be_present
    end

    it "renders the edit page and the party tab without inline style nor literal colour" do
      [ edit_path, gm_tab_path ].each do |path|
        get path

        expect(response.body).not_to match(/\sstyle=|#[0-9a-fA-F]{6}\b/), "inline style or colour on #{path}"
      end
    end

    it "uses real interactive elements (no clickable div or span) on the edit page and for the access" do
      [ edit_path, gm_tab_path ].each do |path|
        get path

        expect(doc.css("main [onclick], main div[role=button], main span[role=button], main div[role=link]")).to be_empty
      end
    end

    it "keeps a single h1 and a coherent heading hierarchy on the edit page" do
      get edit_path

      levels = doc.css("h1, h2, h3, h4, h5, h6").map { |node| node.name[1].to_i }
      expect(levels.count(1)).to eq(1)
      levels.each_cons(2) { |a, b| expect(b - a).to be <= 1 }
    end

    it "takes the static texts of the edit page from config/locales/fr.yml" do
      file = Rails.root.join("app/views/party_pitches/edit.html.erb")
      literal = file.read.gsub(/<%.*?%>/m, "").gsub(/<[^>]+>/m, " ").scan(/[[:alpha:]]{4,}/)

      expect(literal).to be_empty, "hard-coded text: #{literal.first(5).join(', ')}"
    end
  end
end
