require "rails_helper"

# Acceptance specs for Trello Hms0KlC7 (saved creation of a player sheet),
# criteria 1, 2, 3, 5, 6, 7 and CSRF (criterion 4 lives in
# bonus_skill_already_acquired_spec.rb). The case "race and job carry the same
# skill" is [À VALIDER]: not tested.
#
# Contract (see the other spec): `POST /parties/:party_id/characters` (JSON),
# parameters `race_id`, `job_id`, `bonus_skill_id`, `points[<characteristic>]`;
# 201 on success; 422 with `{ "errors": { "<field>": [ ... ] } }` on a
# validation refusal, field keys: `points` (sum), `race`, `job`,
# `bonus_skill`, `user` (second sheet). A visitor gets a redirect or 401, an
# account that is not a player of the table (stranger, player of another
# table, game master) gets a refusal (403 or 404) and nothing is written.
RSpec.describe "Creation of a player sheet", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { create_account.tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account.tap { |account| join(party, account, player_role) } }
  let!(:other_table_player) { create_account.tap { |account| join(other_party, account, player_role) } }
  let!(:stranger) { create_account }
  let!(:race) { create(:race, universe: party.universe, dexterity_modifier: 3, own_skill: "Night vision") }
  let!(:job) { create(:job, universe: party.universe, charisma_modifier: -1, own_skill: "Tracking") }
  let!(:foreign_race) { create(:race, universe: other_party.universe) }
  let!(:foreign_job) { create(:job, universe: other_party.universe) }
  let!(:bonus) { create(:skill, name: "Climbing") }
  let(:points) { { strength: 2, dexterity: 2, constitution: 2, intelligence: 0, wisdom: 0, charisma: 0 } }

  def valid_params(overrides = {})
    { name: "Aldra", race_id: race.id, job_id: job.id, bonus_skill_id: bonus.id, points: points }.merge(overrides)
  end

  def create_sheet(params = valid_params, target: party)
    post "/parties/#{target.id}/characters", params: params, as: :json
  end

  def errors = response.parsed_body["errors"]

  def expect_validation_refusal(field = nil)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(errors).to be_present
    expect(errors.keys).to include(field.to_s) if field
    expect(errors.values.flatten.join(" ")).not_to match(/translation missing/i)
  end

  # A refusal only means something if the very same player is served a valid request.
  def expect_refused_without_write(params, field = nil)
    expect { create_sheet(params) }.not_to change(Character, :count)
    expect_validation_refusal(field)
  end

  describe "criterion 1: isolation matrix (anonyme, étranger, autre table, partie inexistante, MJ, joueur)" do
    it "redirects or answers 401 to an anonyme visitor and writes nothing" do
      expect { create_sheet }.not_to change(Character, :count)

      expect(response.status == 401 || response.redirect?).to be(true)
    end

    it "gives a stranger a 404 and writes nothing" do
      sign_in_via_form(email: stranger.email)

      expect { create_sheet }.not_to change(Character, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "gives a player of another table a 404 and writes nothing" do
      sign_in_via_form(email: other_table_player.email)

      expect { create_sheet }.not_to change(Character, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "gives a stranger exactly the same answer as for a party that does not exist" do
      sign_in_via_form(email: stranger.email)
      create_sheet
      foreign = [ response.status, response.parsed_body ]
      post "/parties/987654321/characters", params: valid_params, as: :json

      expect(foreign.first).to eq(404)
      expect([ response.status, response.parsed_body ]).to eq(foreign)
    end

    it "refuses the game master of the party (403 or 404) and writes nothing" do
      sign_in_via_form(email: game_master.email)

      expect { create_sheet }.not_to change(Character, :count)
      expect(response).to have_http_status(:forbidden).or have_http_status(:not_found)
    end

    it "serves the player of the party with the very same request" do
      sign_in_via_form(email: player.email)

      expect { create_sheet }.to change(Character, :count).by(1)
      expect(response).to have_http_status(:created)
    end
  end

  describe "with CSRF protection enabled" do
    around { |example| with_forgery_protection { example.run } }

    def sign_in_through_form(account)
      token = csrf_token_from("/users/sign_in")
      post "/users/sign_in", params: { authenticity_token: token, user: { email: account.email, password: valid_password } }
    end

    def page_token
      get "/users/edit"
      response.body[/name="csrf-token" content="([^"]+)"/, 1]
    end

    def post_with(token)
      headers = { "ACCEPT" => "application/json" }
      headers["X-CSRF-Token"] = token if token
      post "/parties/#{party.id}/characters", params: valid_params, headers: headers
    end

    before { sign_in_through_form(player) }

    it "creates the sheet when the CSRF token is valid" do
      expect { post_with(page_token) }.to change(Character, :count).by(1)
      expect(response).to have_http_status(:created)
    end

    it "refuses a request without a CSRF token and writes nothing" do
      expect { post_with(nil) }.not_to change(Character, :count)
      expect(response).not_to have_http_status(:created)
    end

    it "refuses a forged CSRF token and writes nothing" do
      expect { post_with("forged-token") }.not_to change(Character, :count)
      expect(response).not_to have_http_status(:created)
    end
  end

  describe "as a player of the table" do
    before { sign_in_via_form(email: player.email) }

    describe "criterion 2: the 6 points" do
      it "refuses a sum of 5" do
        expect_refused_without_write(valid_params(points: points.merge(constitution: 1)))
      end

      it "refuses a sum of 7" do
        expect_refused_without_write(valid_params(points: points.merge(constitution: 3)))
      end

      it "refuses a negative point even when the sum is 6" do
        expect_refused_without_write(valid_params(points: points.merge(constitution: 4, intelligence: -2)))
      end

      it "refuses missing points" do
        expect_refused_without_write(valid_params.except(:points))
      end

      it "accepts 6 points on a single characteristic (no ceiling)" do
        expect { create_sheet(valid_params(points: { strength: 6 })) }.to change(Character, :count).by(1)
        expect(response).to have_http_status(:created)
        expect(Character.last.strength_points).to eq(6)
      end

      it "serves the same player once the sum is 6" do
        expect_refused_without_write(valid_params(points: points.merge(constitution: 1)))
        expect { create_sheet }.to change(Character, :count).by(1)
        expect(response).to have_http_status(:created)
      end
    end

    describe "criterion 3: universe of the table and global pool" do
      it "refuses a race of another universe with a plain error" do
        expect_refused_without_write(valid_params(race_id: foreign_race.id), :race)
      end

      it "refuses a job of another universe with a plain error" do
        expect_refused_without_write(valid_params(job_id: foreign_job.id), :job)
      end

      it "refuses a bonus skill that is not in the pool" do
        expect_refused_without_write(valid_params(bonus_skill_id: Skill.maximum(:id).to_i + 1000), :bonus_skill)
      end

      it "refuses a missing bonus skill" do
        expect_refused_without_write(valid_params.except(:bonus_skill_id), :bonus_skill)
      end

      it "serves the same player with a race, a job and a skill of the table" do
        expect_refused_without_write(valid_params(race_id: foreign_race.id), :race)
        expect { create_sheet }.to change(Character, :count).by(1)
        expect(response).to have_http_status(:created)
      end
    end

    describe "criterion 5: a single sheet per player and per party" do
      it "refuses a second creation and keeps the first sheet unchanged" do
        create_sheet
        first = Character.find_by!(user_id: player.id, party_id: party.id)
        before_values = first.attributes

        other_bonus = create(:skill, name: "Swimming")
        expect { create_sheet(valid_params(bonus_skill_id: other_bonus.id, points: { strength: 6 })) }
          .not_to change(Character, :count)

        expect_validation_refusal
        expect(first.reload.attributes).to eq(before_values)
      end

      it "refuses a double submission of the same request" do
        create_sheet
        expect { create_sheet }.not_to change(Character, :count)
        expect_validation_refusal
      end
    end

    describe "criterion 6: forged identifiers and derived values are ignored" do
      it "attaches the sheet to the signed-in account, never to a forged user_id" do
        create_sheet(valid_params(user_id: game_master.id, character: { user_id: game_master.id }))

        expect(response).to have_http_status(:created)
        expect(Character.where(user_id: game_master.id)).to be_empty
        expect(Character.last.user_id).to eq(player.id)
      end

      it "attaches the sheet to the party of the URL, never to a forged party_id" do
        create_sheet(valid_params(party_id: other_party.id, character: { party_id: other_party.id }))

        expect(response).to have_http_status(:created)
        expect(Character.where(party_id: other_party.id)).to be_empty
        expect(Character.last.party_id).to eq(party.id)
      end

      it "ignores forged final characteristics and hit points" do
        create_sheet(valid_params(total: 99, hit_points: 999, characteristics: { strength: { total: 99, modifier: 44 } },
                                  strength_total: 99, dexterity: 99, defense: 50))

        expect(response).to have_http_status(:created)
        expect(Character.last).to have_attributes(strength_points: 2, dexterity_points: 2, constitution_points: 2,
                                                  intelligence_points: 0, wisdom_points: 0, charisma_points: 0)
      end

      it "ignores a forged id, timestamps and own skill of the race" do
        create_sheet(valid_params(id: 1, created_at: "2000-01-01T00:00:00Z", own_skill: "Climbing"))

        expect(response).to have_http_status(:created)
        expect(Character.last.created_at).to be > 1.day.ago
        expect(Character.last.race.own_skill).to eq("Night vision")
      end
    end

    describe "criterion 7: success" do
      it "answers 201, stores the sheet with the same choices and the 6 points" do
        expect { create_sheet }.to change(Character, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(Character.find_by!(user_id: player.id, party_id: party.id))
          .to have_attributes(race_id: race.id, job_id: job.id, bonus_skill_id: bonus.id,
                              strength_points: 2, dexterity_points: 2, constitution_points: 2,
                              intelligence_points: 0, wisdom_points: 0, charisma_points: 0)
      end

      it "gives final characteristics equal to the server calculation (10 + race + job + points)" do
        create_sheet
        sheet = Character.last
        result = Rules::CharacterSheet.call(
          race: sheet.race, job: sheet.job, bonus_skill: sheet.bonus_skill,
          points: Character::POINT_COLUMNS.to_h { |column| [ column.to_s.delete_suffix("_points").to_sym, sheet[column] ] }
        )

        expect(result.characteristics[:dexterity]).to include(total: 15, modifier: 2)
        expect(result.characteristics[:charisma]).to include(total: 9, modifier: -1)
        expect(result.skills.map { |skill| skill[:name] }).to eq([ "Night vision", "Tracking", "Climbing" ])
      end
    end
  end
end
