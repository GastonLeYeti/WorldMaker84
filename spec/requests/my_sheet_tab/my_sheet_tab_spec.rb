require "rails_helper"

# Acceptance specs for Trello W4wYBtsg ("Écran : onglet « Ma fiche » du
# joueur (caractéristiques, trois compétences et origine, PV)").
#
# Contract asked of the developer (names fixed by the acceptance specs):
# - the page is declared in the tab registry: the entry `my_sheet` visible to
#   the role `player` carries `page: ->(party) { path }`
#   (TabRegistry.find(:my_sheet, :player).path_for(party)); the route itself is
#   the developer's choice. It is an HTML page of the party shell
#   (PartyShellController, `shell_tab :my_sheet`), its content inside the
#   turbo-frame of the shell (TabRailComponent::CONTENT_FRAME);
# - it shows the sheet of the signed-in account in this party only, looked up
#   on the server (never from an identifier of the request). Every figure
#   comes from the server (Rules::CharacterSheet, Character#max_hit_points,
#   i.e. the values of OwnCharacterSheetProjection, Trello QpCU9UWZ), never
#   computed in the browser;
# - per characteristic, an element `[data-characteristic="<key>"]` (strength,
#   dexterity, constitution, intelligence, wisdom, charisma) whose text holds
#   the French name, the total, the signed modifier and the decomposition
#   "Base 10", "Race +3", "Métier 0", "Points 1" in that order
#   (CharacteristicTileComponent already renders it);
# - per skill, an element `[data-skill-origin="<origin>"]` (racial, job,
#   bonus) whose text holds the origin label ("Raciale", "Métier", "Bonus")
#   and the name of the skill;
# - the max hit points in an element `[data-sheet-value="max_hit_points"]`
#   whose text holds the label "Points de vie" and the value;
# - a player of the table without a sheet is redirected to the creation
#   screen of the table (GET /parties/:party_id/characters/new);
# - every text comes from config/locales/fr.yml.
# The anonymous visitor follows the [OBLIGATOIRE] isolation matrix of
# docs/strategie-tests.md (redirect to the sign-in page for an HTML page),
# with no data of the sheet.
# Not automatable here: contrast >= 4.5:1 and targets >= 44 px (axe audit and
# screenshots in the PR), visual conformity with the "Ma fiche" mockup.
RSpec.describe "My sheet tab of a player", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include CharacterCreationScreenHelpers

  let(:universe) { create(:universe, name: "Valmorne") }
  let(:party) { create(:party, :ready, name: "La Marche des Neuf Portes", universe: universe) }
  let(:other_party) { create(:party, :ready, name: "Table voisine") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:fellow) { create_account(3).tap { |account| join(party, account, player_role) } }
  let(:stranger) { create_account(4) }
  let(:other_table_player) { create_account(5).tap { |account| join(other_party, account, player_role) } }

  let(:race) { create(:race, universe: universe, name: "Humaine", dexterity_modifier: 3, own_skill: "Persuasion") }
  let(:job) { create(:job, universe: universe, name: "Rôdeuse", charisma_modifier: -1, hit_die: "d10", own_skill: "Survie") }
  let(:bonus_skill) { create(:skill, name: "Discrétion") }
  let(:character) do
    create(:character, party: party, user: player, race: race, job: job, bonus_skill: bonus_skill,
                       strength_points: 2, dexterity_points: 1, constitution_points: 3,
                       intelligence_points: 0, wisdom_points: 0, charisma_points: 0)
  end

  let(:fellow_race) { create(:race, universe: universe, name: "Elfe des cimes", own_skill: "Arcanes secrètes") }
  let(:fellow_job) { create(:job, universe: universe, name: "Barde errant", hit_die: "d6", own_skill: "Chant ancien") }
  let(:fellow_character) do
    create(:character, party: party, user: fellow, race: fellow_race, job: fellow_job,
                       bonus_skill: create(:skill, name: "Dressage"),
                       strength_points: 0, dexterity_points: 0, constitution_points: 0,
                       intelligence_points: 0, wisdom_points: 0, charisma_points: 6)
  end

  let(:origin_labels) { { racial: "Raciale", job: "Métier", bonus: "Bonus" } }

  def my_sheet_path(for_party = party)
    path = TabRegistry.find(:my_sheet, :player)&.path_for(for_party)
    raise "the player entry `my_sheet` of TabRegistry has no page (feature absent)" if path.nil?

    path
  end

  def creation_screen_path(for_party = party) = "/parties/#{for_party.id}/characters/new"

  def sign_in(account) = sign_in_via_form(email: account.email)

  def doc = Nokogiri::HTML5(response.body)

  def content
    frame = doc.at_css("turbo-frame##{TabRailComponent::CONTENT_FRAME}")
    raise RSpec::Expectations::ExpectationNotMetError, "no content frame of the party shell on the page" if frame.nil?

    frame
  end

  def content_text = content.text.squish

  def without_csrf(body) = body.gsub(/csrf-token" content="[^"]+"/, "").gsub(/name="authenticity_token" value="[^"]+"/, "")

  # The 404 page of an unknown party, served to the account currently signed in.
  def unknown_party_not_found_body
    get my_sheet_path.sub(%r{/parties/#{party.id}(?=/|\z)}, "/parties/#{Party.maximum(:id).to_i + 1_000}")
    expect(response).to have_http_status(:not_found)
    without_csrf(response.body)
  end

  def expected_sheet
    Rules::CharacterSheet.call(race: race, job: job, bonus_skill: bonus_skill,
                               points: { strength: 2, dexterity: 1, constitution: 3, intelligence: 0, wisdom: 0, charisma: 0 })
  end

  # Any piece of a sheet of the table that must not leak.
  def expect_no_sheet_data(body, *records)
    records.each do |record|
      expect(body).not_to include(record.name)
      expect(body).not_to include(record.own_skill) if record.respond_to?(:own_skill)
    end
  end

  describe "criterion 1: an anonymous visitor or an account that is not a member gets no data of the sheet" do
    before { character }

    it "sends an anonymous visitor to the sign-in page ([OBLIGATOIRE] isolation matrix), with no data of the sheet" do
      get my_sheet_path

      expect(response).to redirect_to("/users/sign_in")
      expect_no_sheet_data(response.body, race, job, bonus_skill)
      expect(response.body).not_to include(party.name)
    end

    {
      "a signed-in stranger who belongs to no table" => :stranger,
      "a player of another table who forges the URL" => :other_table_player
    }.each do |label, account|
      it "answers 404 to #{label}, with the very page of an unknown party and no data of the sheet" do
        sign_in(public_send(account))
        expected_body = unknown_party_not_found_body

        get my_sheet_path

        expect(response).to have_http_status(:not_found)
        expect(without_csrf(response.body)).to eq(expected_body)
        expect_no_sheet_data(response.body, race, job, bonus_skill)
        expect(response.body).not_to include(party.name)
      end
    end

    it "never serves the sheet of a player to the game master of the table on this player page" do
      sign_in(game_master)

      get my_sheet_path

      expect(response).not_to have_http_status(:ok)
      expect(response.status).to eq(404).or be_between(300, 399)
      expect_no_sheet_data(response.body, race, job, bonus_skill)
    end
  end

  describe "criterion 2: a member player without a sheet is sent to the creation screen of the table, without error" do
    it "redirects the player to the creation screen of this table, which then opens" do
      fellow_character
      sign_in(player)

      get my_sheet_path

      expect(response).to have_http_status(:redirect)
      expect(URI(response.location).path).to eq(creation_screen_path)
      follow_redirect!
      expect(response).to have_http_status(:ok)
    end

    it "does not show the sheet of another player of the table instead" do
      fellow_character
      sign_in(player)

      get my_sheet_path

      expect_no_sheet_data(response.body, fellow_race, fellow_job)
    end

    it "redirects to the creation screen of this table even when the player has a sheet in another table" do
      join(other_party, player, player_role)
      elsewhere_race = create(:race, universe: other_party.universe, name: "Race d'ailleurs", own_skill: "Secret d'ailleurs")
      create(:character, party: other_party, user: player, race: elsewhere_race,
                         job: create(:job, universe: other_party.universe, name: "Métier d'ailleurs"))
      sign_in(player)

      get my_sheet_path

      expect(URI(response.location.to_s).path).to eq(creation_screen_path)
      expect_no_sheet_data(response.body, elsewhere_race)
    end
  end

  describe "criterion 3: a player with a sheet sees exactly the values of the server projection" do
    before do
      character
      fellow_character
      sign_in(player)
      get my_sheet_path
    end

    it "serves the page in the party shell, with the race and the job of the sheet" do
      expect(response).to have_http_status(:ok)
      expect(content_text).to include("Humaine")
      expect(content_text).to include("Rôdeuse")
    end

    it "marks « Ma fiche » as the active tab of the rail" do
      active = doc.css("[data-tab-rail] [aria-current='page']")
      expect(active.map { |node| node["data-tab-key"] }).to eq([ "my_sheet" ])
    end

    CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.each do |key, french_name|
      it "shows #{french_name} with its total, its modifier and its decomposition Base · Race · Métier · Points" do
        values = expected_sheet.characteristics.fetch(key)
        tile = content.at_css("[data-characteristic='#{key}']")

        expect(tile).not_to be_nil, "no [data-characteristic='#{key}'] element in the tab"
        text = tile.text.squish
        expect(text).to include(french_name)
        expect(text).to match(standalone_number(values.fetch(:total)))
        expect(text).to include(signed(values.fetch(:modifier)))
        expect(text).to match(decomposition_pattern(race: values.fetch(:race), job: values.fetch(:job), points: values.fetch(:points)))
      end
    end

    it "shows the six characteristics once each, and the values computed by the server (Dextérité 14, +2)" do
      keys = content.css("[data-characteristic]").map { |node| node["data-characteristic"] }
      expect(keys).to match_array(CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.keys.map(&:to_s))
      dexterity = content.at_css("[data-characteristic='dexterity']").text.squish
      expect(dexterity).to match(standalone_number(14))
      expect(dexterity).to include("+2")
    end

    it "shows the three skills, each with its origin (Raciale · Métier · Bonus)" do
      expected_sheet.skills.each do |skill|
        node = content.at_css("[data-skill-origin='#{skill[:origin]}']")

        expect(node).not_to be_nil, "no [data-skill-origin='#{skill[:origin]}'] element in the tab"
        expect(node.text.squish).to include(skill[:name], origin_labels.fetch(skill[:origin]))
      end
      expect(content.css("[data-skill-origin]").size).to eq(3)
    end

    it "shows the max hit points computed by the server (d10 + 2 × Constitution modifier = 12)" do
      node = content.at_css("[data-sheet-value='max_hit_points']")

      expect(node).not_to be_nil, "no [data-sheet-value='max_hit_points'] element in the tab"
      expect(character.max_hit_points).to eq(12)
      expect(node.text.squish).to include("Points de vie")
      expect(node.text.squish).to match(standalone_number(character.max_hit_points))
    end

    it "shows neither level, nor weight, nor defence, nor the mockup hit points (27 / 34)" do
      expect(content_text).not_to match(/niveau|poids|défense|\bkg\b/i)
      expect(content_text).not_to match(%r{\b27\s*/|/\s*34\b})
      expect(content.css("[data-sheet-value='defense'], [data-sheet-value='level'], [data-sheet-value='weight']")).to be_empty
    end

    it "shows nothing of the sheet of another player of the table" do
      expect_no_sheet_data(response.body, fellow_race, fellow_job)
      expect(response.body).not_to include("Dressage")
    end

    it "shows no e-mail address anywhere (text, attributes, embedded data)" do
      [ game_master, player, fellow ].each { |member| expect(response.body).not_to include(member.email) }
      expect(response.body).not_to match(/[\w.+-]+@[\w-]+\.[\w.-]+/)
    end

    it "sends nothing that could modify the sheet (no form in the tab)" do
      expect(content.css("form").reject { |form| form["method"].to_s.casecmp?("get") }).to be_empty
    end
  end

  describe "criterion 3: the sheet shown never depends on an identifier forged in the request" do
    it "keeps showing the own sheet when the query names another player or another sheet" do
      character
      fellow_character
      sign_in(player)

      get "#{my_sheet_path}?#{{ user_id: fellow.id, character_id: fellow_character.id, id: fellow_character.id }.to_query}"

      expect(response).to have_http_status(:ok)
      expect(content_text).to include("Humaine")
      expect_no_sheet_data(response.body, fellow_race, fellow_job)
    end

    it "escapes the names coming from the game master (race, job, skill) as text" do
      race.update!(name: "<script>alert(1)</script>")
      job.update!(own_skill: "<img src=x onerror=alert(2)>")
      character
      sign_in(player)

      get my_sheet_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
      expect(doc.css("script").map(&:text).join).not_to include("alert(1)")
      expect(doc.css("[onerror]")).to be_empty
    end
  end

  describe "criterion 4: blocks, hierarchy, labels from config/locales/fr.yml and accessibility" do
    before do
      character
      sign_in(player)
      get my_sheet_path
    end

    it "shows the blocks Caractéristiques, Compétences and Points de vie as headings or labels taken from fr.yml" do
      %w[Caractéristiques Compétences].each do |label|
        expect(content.css("h1, h2, h3").map { |node| node.text.squish }).to include(label)
        expect(locale_values).to include(label)
      end
      expect(locale_values).to include("Points de vie", "Raciale", "Métier", "Bonus")
    end

    it "writes every visible text and accessible name of the tab with fr.yml or the data of the sheet" do
      data = [ party.name, universe.name, race.name, job.name, race.own_skill, job.own_skill, bonus_skill.name, player.pseudo, player.readable_id ]

      expect(unlocalized_texts(content, data)).to be_empty
    end

    it "has no inline style attribute, no literal colour, a single h1 and a coherent heading hierarchy" do
      expect(content.to_html).not_to match(/\sstyle=|#[0-9a-fA-F]{6}\b/)
      levels = doc.css("h1, h2, h3, h4, h5, h6").map { |node| node.name[1].to_i }
      expect(levels.count(1)).to eq(1)
      levels.each_cons(2) { |a, b| expect(b - a).to be <= 1 }
    end

    it "gives an accessible name to every interactive element and hides decorative icons" do
      interactive_nodes(content).each do |node|
        expect(accessible_name(doc, node)).to be_present, "interactive element without accessible name: #{node.to_html[0, 120]}"
      end
      content.css("svg").each do |svg|
        named = svg["aria-label"].present? || svg.at_css("title")
        expect(svg["aria-hidden"] == "true" || named).to be_truthy, "svg neither hidden nor named: #{svg.to_html[0, 120]}"
      end
    end
  end
end
