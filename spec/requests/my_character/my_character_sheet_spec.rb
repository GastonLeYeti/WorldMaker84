require "rails_helper"

# Acceptance spec for Trello QpCU9UWZ « Lecture de « Ma fiche » : projection en
# liste blanche (caractéristiques décomposées, trois compétences et origine, PV) ».
#
# Contract fixed by the acceptance specs:
# - route: `GET /parties/:party_id/character` (singular: the sheet of the
#   signed-in account in that party, never an identifier of the request),
#   answering JSON when asked with `Accept: application/json`;
# - the party is loaded through the PartyPolicy scope (PartyScoped): a visitor
#   is refused (401 or redirect), an account outside the table gets 404;
# - a member without a sheet gets 200 with exactly `{ "character": null }`;
# - a player with a sheet gets 200 with `{ "character": { ... } }` whose keys
#   are an allow-list (no identifier, no e-mail, no account reference):
#     "race"            => { "name" }
#     "job"             => { "name" } (optionally "hit_die")
#     "characteristics" => the six keys strength, dexterity, constitution,
#                          intelligence, wisdom, charisma, each exactly
#                          { "base", "race", "job", "points", "total", "modifier" }
#     "skills"          => three entries, each exactly { "name", "origin" },
#                          origins "racial", "job", "bonus" (same values as
#                          the creation JSON of Hms0KlC7)
#     "max_hit_points"  => Integer computed by the server (Character#max_hit_points)
#   Only "race", "job", "characteristics", "skills" and "max_hit_points" may
#   appear; defense and inventory are out of scope of the ticket.
# - forged identifiers (`id`, `character_id`, `user_id` in the query, or a
#   `/parties/:party_id/characters/:id` path) never return another sheet.
#
# Race and job always carry distinct own skills here: the case « race and job
# with the same skill » is an open point (docs/points-ouverts.md).
RSpec.describe "Ma fiche (reading the own sheet of a party)", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:json_headers) { { "ACCEPT" => "application/json" } }
  let(:characteristic_keys) { %w[strength dexterity constitution intelligence wisdom charisma] }
  let(:decomposition_keys) { %w[base race job points total modifier] }
  let(:allowed_character_keys) { %w[race job characteristics skills max_hit_points] }

  let(:party) { create(:party, :ready) }
  let(:other_party) { create(:party, :ready) }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:tablemate) { create_account(3).tap { |account| join(party, account, player_role) } }
  let!(:stranger) { create_account(4) }
  let!(:other_table_player) { create_account(5).tap { |account| join(other_party, account, player_role) } }

  let(:elf) { create(:race, universe: party.universe, name: "Sylvain", own_skill: "Vision nocturne") }
  let(:ranger) { create(:job, universe: party.universe, name: "Pisteur", own_skill: "Pistage", hit_die: "d8") }
  let(:dwarf) do
    create(:race, universe: party.universe, name: "Nain", own_skill: "Forge des runes", constitution_modifier: 2)
  end
  let(:warrior) do
    create(:job, universe: party.universe, name: "Guerrier", own_skill: "Parade", hit_die: "d12", constitution_modifier: 2)
  end
  let(:insight) { create(:skill, name: "Perspicacité") }
  let(:stealth) { create(:skill, name: "Discrétion") }

  # Sheet of +account+: Constitution 10 + race + job + 2 spread points.
  def create_sheet(account, race:, job:, bonus:)
    create(:character, party: party, user: account, race: race, job: job, bonus_skill: bonus,
                       strength_points: 2, dexterity_points: 2, constitution_points: 2,
                       intelligence_points: 0, wisdom_points: 0, charisma_points: 0)
  end

  def my_sheet_path(target = party) = "/parties/#{target.id}/character"

  def read_my_sheet(target = party, params: {})
    get my_sheet_path(target), params: params, headers: json_headers
  end

  # The projected sheet of a JSON answer; fails clearly on any other answer.
  def sheet_json
    expect(response.media_type).to eq("application/json"), "expected a JSON answer, got #{response.status} #{response.media_type}"
    response.parsed_body.fetch("character")
  end

  # Every key of a JSON tree, at any depth.
  def all_keys(node)
    case node
    when Hash then node.keys.map(&:to_s) + node.values.flat_map { |value| all_keys(value) }
    when Array then node.flat_map { |value| all_keys(value) }
    else []
    end
  end

  # Checks the body names nothing of +sheets+ (race, job, own skills, bonus skill).
  def expect_none_of(*sheets)
    body = response.body.to_s
    sheets.each do |sheet|
      [ sheet.race.name, sheet.job.name, sheet.race.own_skill, sheet.job.own_skill, sheet.bonus_skill.name ].each do |text|
        expect(body).not_to include(text)
      end
    end
  end

  # Checks the body carries no sheet data at all: nothing of +sheets+ and no
  # characteristic, skill nor hit point entry of any sheet.
  def expect_no_sheet_data(*sheets)
    expect_none_of(*sheets)
    expect(response.body.to_s).not_to match(/max_hit_points|characteristics|"skills"/)
  end

  describe "criterion 1: Étant donné un anonyme ou un compte non membre de la partie / Quand il demande « Ma fiche » " \
           "(identifiant de partie forgé compris) / Alors la réponse est un refus ou un 404 sans aucune donnée de fiche" do
    let!(:player_sheet) { create_sheet(player, race: elf, job: ranger, bonus: insight) }

    it "refuses the anonyme visitor (401 or redirect) without any sheet data" do
      read_my_sheet

      expect(response.status == 401 || response.redirect?).to be(true), "expected 401 or a redirect, got #{response.status}"
      expect_no_sheet_data(player_sheet)
    end

    it "answers 404 to the étranger (no membership anywhere) on the id of the party, without any sheet data" do
      sign_in_via_form(email: stranger.email)
      read_my_sheet

      expect(response).to have_http_status(:not_found)
      expect_no_sheet_data(player_sheet)
    end

    it "answers 404 to the joueur d'une autre table who forges the id of the party, without any sheet data" do
      other_party_sheet = create(:character, party: other_party, user: other_table_player)
      sign_in_via_form(email: other_table_player.email)
      read_my_sheet

      expect(response).to have_http_status(:not_found)
      expect_no_sheet_data(player_sheet, other_party_sheet)
    end

    it "answers 404 to a player on a forged unknown party id" do
      sign_in_via_form(email: player.email)
      get "/parties/#{Party.maximum(:id).to_i + 1000}/character", headers: json_headers

      expect(response).to have_http_status(:not_found)
      expect_no_sheet_data(player_sheet)
    end
  end

  describe "criterion 2: Étant donné deux joueurs de la même table / Quand le premier tente de lire la fiche du second " \
           "(identifiant de fiche forgé) / Alors il reçoit un 404 ; « Ma fiche » ne renvoie jamais que la fiche du compte connecté" do
    let!(:tablemate_sheet) { create_sheet(tablemate, race: dwarf, job: warrior, bonus: stealth) }

    context "when the first player has a sheet" do
      let!(:player_sheet) { create_sheet(player, race: elf, job: ranger, bonus: insight) }

      before { sign_in_via_form(email: player.email) }

      it "returns the sheet of the signed-in account (its race, job and bonus skill), never the tablemate's" do
        read_my_sheet

        expect(response).to have_http_status(:ok)
        expect(sheet_json.dig("race", "name")).to eq("Sylvain")
        expect(sheet_json.dig("job", "name")).to eq("Pisteur")
        expect(sheet_json["skills"].map { |skill| skill["name"] }).to contain_exactly("Vision nocturne", "Pistage", "Perspicacité")
        expect_none_of(tablemate_sheet)
      end

      it "ignores forged id, character_id and user_id in the query and still returns the own sheet only" do
        read_my_sheet(params: { id: tablemate_sheet.id, character_id: tablemate_sheet.id, user_id: tablemate.id })

        expect(response).to have_http_status(:ok)
        expect(sheet_json["skills"].map { |skill| skill["name"] }).to contain_exactly("Vision nocturne", "Pistage", "Perspicacité")
        expect_none_of(tablemate_sheet)
      end

      it "answers 404 on the forged path of the tablemate's sheet id, without its data" do
        get "/parties/#{party.id}/characters/#{tablemate_sheet.id}", headers: json_headers

        expect(response).to have_http_status(:not_found)
        expect_no_sheet_data(tablemate_sheet)
      end
    end

    context "when the first player has no sheet yet" do
      before { sign_in_via_form(email: player.email) }

      it "never falls back on the tablemate's sheet, even with forged identifiers" do
        read_my_sheet(params: { id: tablemate_sheet.id, character_id: tablemate_sheet.id, user_id: tablemate.id })

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq("character" => nil)
        expect_no_sheet_data(tablemate_sheet)
      end
    end

    it "never returns a player's sheet to the game master of the party (Ma fiche is the own sheet only)" do
      sign_in_via_form(email: game_master.email)
      read_my_sheet

      expect([ 200, 404 ]).to include(response.status), "expected 200 (no sheet) or 404, got #{response.status}"
      expect(response.parsed_body).to eq("character" => nil) if response.status == 200
      expect_no_sheet_data(tablemate_sheet)
    end
  end

  describe "criterion 3: Étant donné une fiche existante / Quand la projection est sérialisée / Alors le test de contrat " \
           "vérifie que seuls les champs de la liste blanche sont présents (jamais d'e-mail ni d'identifiant interne d'un autre compte)" do
    let!(:player_sheet) { create_sheet(player, race: elf, job: ranger, bonus: insight) }

    before do
      sign_in_via_form(email: player.email)
      read_my_sheet
    end

    it "answers a single top-level key « character »" do
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.keys).to eq([ "character" ])
    end

    it "exposes only the allow-listed keys of the sheet, with the mandatory ones present" do
      expect(sheet_json.keys - allowed_character_keys).to be_empty
      expect(sheet_json.keys).to include("characteristics", "skills", "max_hit_points", "race", "job")
    end

    it "projects the race as its name only and the job as its name (and optionally its hit die)" do
      expect(sheet_json["race"].keys).to eq([ "name" ])
      expect(sheet_json["job"].keys).to include("name")
      expect(sheet_json["job"].keys - %w[name hit_die]).to be_empty
    end

    it "projects exactly the six characteristics, each with exactly its decomposition keys" do
      expect(sheet_json["characteristics"].keys).to match_array(characteristic_keys)
      sheet_json["characteristics"].each_value do |characteristic|
        expect(characteristic.keys).to match_array(decomposition_keys)
      end
    end

    it "projects each skill with exactly a name and an origin" do
      expect(sheet_json["skills"].size).to eq(3)
      sheet_json["skills"].each { |skill| expect(skill.keys).to match_array(%w[name origin]) }
    end

    it "never exposes an identifier (id, *_id) nor an e-mail key at any depth" do
      keys = all_keys(response.parsed_body)

      expect(keys).not_to include("id")
      expect(keys.grep(/_id\z|email|password|token/i)).to be_empty
    end

    it "never exposes an e-mail address, the internal id of an account, nor a pseudo of another account" do
      body = response.body

      [ player, tablemate, game_master ].each { |account| expect(body).not_to include(account.email) }
      expect(body).not_to match(/@example\.com/)
      expect(body).not_to include(game_master.pseudo, tablemate.pseudo)
    end
  end

  describe "criterion 4: Étant donné un joueur membre qui n'a pas encore de fiche / Quand il demande « Ma fiche » / " \
           "Alors la réponse indique « aucune fiche » sans donnée et sans erreur serveur" do
    before { sign_in_via_form(email: player.email) }

    it "answers 200 with exactly { character: null }" do
      read_my_sheet

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("character" => nil)
    end

    it "creates nothing while reading" do
      expect { read_my_sheet }.not_to change(Character, :count)
    end
  end

  describe "criterion 5: Étant donné un métier d8 et Constitution 12, puis un métier d12 et Constitution 16 / Quand le joueur " \
           "lit sa fiche / Alors les PV valent 10 puis 18, les trois compétences portent leur origine (Raciale, Métier, Bonus) " \
           "et chaque caractéristique expose Base · Race · Métier · Points" do
    context "with a d8 job and a final Constitution of 12" do
      let!(:player_sheet) { create_sheet(player, race: elf, job: ranger, bonus: insight) }

      before do
        sign_in_via_form(email: player.email)
        read_my_sheet
      end

      it "reads 10 max hit points (8 + 2 x 1)" do
        expect(sheet_json["max_hit_points"]).to eq(10)
      end

      it "exposes the Constitution decomposition Base 10 · Race 0 · Métier 0 · Points 2, total 12, modifier +1" do
        expect(sheet_json.dig("characteristics", "constitution"))
          .to eq("base" => 10, "race" => 0, "job" => 0, "points" => 2, "total" => 12, "modifier" => 1)
      end

      it "gives the three skills their origin: racial, job, bonus" do
        expect(sheet_json["skills"]).to contain_exactly(
          { "name" => "Vision nocturne", "origin" => "racial" },
          { "name" => "Pistage", "origin" => "job" },
          { "name" => "Perspicacité", "origin" => "bonus" }
        )
      end

      it "exposes Base · Race · Métier · Points for every characteristic, total = sum and modifier from the total" do
        sheet_json["characteristics"].each do |key, characteristic|
          expect(characteristic["base"]).to eq(10), "base of #{key}"
          expect(characteristic["total"]).to eq(characteristic.values_at("base", "race", "job", "points").sum), "total of #{key}"
          expect(characteristic["modifier"]).to eq((characteristic["total"] - 10).div(2)), "modifier of #{key}"
        end
        expect(sheet_json["characteristics"].transform_values { |c| c["points"] })
          .to eq("strength" => 2, "dexterity" => 2, "constitution" => 2, "intelligence" => 0, "wisdom" => 0, "charisma" => 0)
      end
    end

    context "with a d12 job and a final Constitution of 16" do
      let!(:player_sheet) { create_sheet(player, race: dwarf, job: warrior, bonus: stealth) }

      before do
        sign_in_via_form(email: player.email)
        read_my_sheet
      end

      it "reads 18 max hit points (12 + 2 x 3)" do
        expect(sheet_json["max_hit_points"]).to eq(18)
      end

      it "exposes the Constitution decomposition Base 10 · Race 2 · Métier 2 · Points 2, total 16, modifier +3" do
        expect(sheet_json.dig("characteristics", "constitution"))
          .to eq("base" => 10, "race" => 2, "job" => 2, "points" => 2, "total" => 16, "modifier" => 3)
      end

      it "gives the three skills their origin: racial, job, bonus" do
        expect(sheet_json["skills"]).to contain_exactly(
          { "name" => "Forge des runes", "origin" => "racial" },
          { "name" => "Parade", "origin" => "job" },
          { "name" => "Discrétion", "origin" => "bonus" }
        )
      end
    end
  end
end
