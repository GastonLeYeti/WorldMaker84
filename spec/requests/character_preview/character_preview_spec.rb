require "rails_helper"

# Acceptance specs for Trello 4Fnj93rC (server-side computation of the
# characteristics of a sheet), criteria 1, 2 and 5 (the preview route).
#
# Contract fixed by the acceptance specs (the ticket leaves the names free):
# - route `POST /parties/:party_id/character_preview` (JSON, no persistence),
#   handled by an authorized controller action; the party is loaded through
#   the PartyPolicy scope (404 outside the table);
# - parameters: `race_id`, `job_id`, `points[<characteristic>]` (integers),
#   `bonus_skill_id` (id of a Skill of the global pool, optional);
# - any member of the table (player or game master) may ask for the preview;
# - a race or a job that does not belong to `party.universe` (or does not
#   exist) gives a 404 and no calculation, like a foreign party;
# - answer 200 JSON: `{ "characteristics": { "<key>": { "base", "race", "job",
#   "points", "total", "modifier" } }, "skills": [ { "name", "origin" } ] }`
#   with origin "racial", "job" or "bonus", built from Rules::CharacterSheet.
RSpec.describe "Preview of the characteristics of a sheet", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:race) { create(:race, universe: party.universe, dexterity_modifier: 3, own_skill: "Night vision") }
  let!(:job) { create(:job, universe: party.universe, charisma_modifier: -1, own_skill: "Tracking") }
  let!(:foreign_race) { create(:race, universe: other_party.universe, strength_modifier: 5) }
  let!(:foreign_job) { create(:job, universe: other_party.universe) }
  let!(:bonus) { create(:skill, name: "Climbing") }

  def query_for(race_id:, job_id:, points: { dexterity: 2 }, bonus_skill_id: nil)
    pairs = { race_id: race_id, job_id: job_id, bonus_skill_id: bonus_skill_id }.compact.to_a
    points.each { |key, value| pairs << [ "points[#{key}]", value ] }
    pairs.map { |key, value| "#{CGI.escape(key.to_s)}=#{CGI.escape(value.to_s)}" }.join("&")
  end

  def preview_path(target, **query) = "/parties/#{target.id}/character_preview?#{query_for(**query)}"

  def snapshot = [ Race, Job, Skill, Party, PartyMembership ].map { |model| model.unscoped.pluck(:id, :updated_at).sort_by(&:first) }

  describe "criterion 1: isolation matrix (anonyme, étranger, joueur d'une autre table, joueur, MJ, 404 hors partie)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :post }
      let(:request_format) { :json }
      let(:party) { create(:party, :ready, name: "Table A") }
      let(:other_party) { create(:party, :ready, name: "Table B") }
      let(:path_for_party) do
        lambda do |target|
          preview_path(target, race_id: create(:race, universe: target.universe).id,
                               job_id: create(:job, universe: target.universe).id)
        end
      end
      # The race and job of the other table's universe, asked under the URL of
      # an accessible party: refused too (universe isolation).
      let(:other_party_resource_path) do
        ->(under, other) { preview_path(under, race_id: create(:race, universe: other.universe).id, job_id: create(:job, universe: under.universe).id) }
      end
      let(:unchanged_data) { -> { snapshot } }
    end
  end

  describe "criterion 1: a refused account is served no calculation" do
    around { |example| with_forgery_protection { example.run } }

    def sign_in_through_form(account)
      token = csrf_token_from("/users/sign_in")
      post "/users/sign_in", params: { authenticity_token: token, user: { email: account.email, password: valid_password } }
    end

    def csrf_for_session
      get "/users/edit"
      response.body[/name="csrf-token" content="([^"]+)"/, 1]
    end

    def preview(target, **query)
      post "/parties/#{target.id}/character_preview", params: query_hash(**query),
                                                       headers: { "ACCEPT" => "application/json", "X-CSRF-Token" => csrf_for_session }
    end

    def query_hash(race_id:, job_id:, points: { dexterity: 2 })
      { race_id: race_id, job_id: job_id, points: points }
    end

    it "gives a stranger the same 404 as for an unknown party and no characteristic" do
      sign_in_through_form(create_account)
      preview(party, race_id: race.id, job_id: job.id)
      foreign = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]
      preview(Struct.new(:id).new(987_654_321), race_id: race.id, job_id: job.id)

      expect(foreign.first).to eq(404)
      expect([ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]).to eq(foreign)
      expect(response.body).not_to include("characteristics")
    end

    it "refuses a request without a CSRF token, even for the game master" do
      gm = create_account.tap { |account| join(party, account, gm_role) }
      sign_in_through_form(gm)
      preview(party, race_id: race.id, job_id: job.id)
      expect(response).to have_http_status(:ok)

      post "/parties/#{party.id}/character_preview", params: query_hash(race_id: race.id, job_id: job.id),
                                                      headers: { "ACCEPT" => "application/json" }

      expect(response).not_to have_http_status(:ok)
      expect(response.body).not_to include("characteristics")
    end
  end

  describe "criterion 2: a race or a job of another universe than the table's" do
    let!(:player) { create_account.tap { |account| join(party, account, player_role) } }

    # A refusal only means something if the same player is served a valid request.
    before do
      sign_in_via_form(email: player.email)
      post "/parties/#{party.id}/character_preview", params: { race_id: race.id, job_id: job.id }, as: :json
      expect(response).to have_http_status(:ok)
    end

    it "refuses a race of another universe and calculates nothing" do
      post "/parties/#{party.id}/character_preview", params: { race_id: foreign_race.id, job_id: job.id }, as: :json

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("characteristics")
    end

    it "refuses a job of another universe and calculates nothing" do
      post "/parties/#{party.id}/character_preview", params: { race_id: race.id, job_id: foreign_job.id }, as: :json

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("characteristics")
    end

    it "refuses a race or a job that does not exist" do
      post "/parties/#{party.id}/character_preview", params: { race_id: 0, job_id: 0 }, as: :json

      expect(response).to have_http_status(:not_found)
    end

    it "refuses a job id that does not exist in the player's universe (kinds are not interchangeable)" do
      missing_job_id = Job.maximum(:id).to_i + 1000
      post "/parties/#{party.id}/character_preview", params: { race_id: race.id, job_id: missing_job_id }, as: :json

      expect(response).to have_http_status(:not_found).or have_http_status(:unprocessable_entity)
      expect(response.body).not_to include("characteristics")
    end
  end

  describe "criterion 5: the preview exposes the decomposition and the skills, and writes nothing" do
    let!(:game_master) { create_account.tap { |account| join(party, account, gm_role) } }
    let(:body) { response.parsed_body }

    before do
      sign_in_via_form(email: game_master.email)
    end

    def ask(**extra)
      post "/parties/#{party.id}/character_preview",
           params: { race_id: race.id, job_id: job.id, points: { dexterity: 2 } }.merge(extra), as: :json
    end

    it "answers 200 with Dexterity 15 (10 · 3 · 0 · 2, modifier 2) and Charisma 9 (modifier -1)" do
      ask

      expect(response).to have_http_status(:ok)
      expect(body["characteristics"]["dexterity"])
        .to eq("base" => 10, "race" => 3, "job" => 0, "points" => 2, "total" => 15, "modifier" => 2)
      expect(body["characteristics"]["charisma"]).to include("job" => -1, "total" => 9, "modifier" => -1)
      expect(body["characteristics"].keys).to eq(%w[strength dexterity constitution intelligence wisdom charisma])
    end

    it "lists the three skills with their origin" do
      ask(bonus_skill_id: bonus.id)

      expect(body["skills"]).to eq([ { "name" => "Night vision", "origin" => "racial" },
                                     { "name" => "Tracking", "origin" => "job" },
                                     { "name" => "Climbing", "origin" => "bonus" } ])
    end

    it "does not trust a total sent by the client: the value is computed server side" do
      ask(total: 99, dexterity: 99, characteristics: { dexterity: { total: 99, modifier: 44 } })

      expect(body["characteristics"]["dexterity"]).to include("total" => 15, "modifier" => 2)
    end

    it "writes nothing in the database" do
      expect { ask(bonus_skill_id: bonus.id) }.not_to(change { snapshot })
      expect(response).to have_http_status(:ok)
    end
  end

  describe "no GET on the preview route" do
    let!(:player) { create_account.tap { |account| join(party, account, gm_role) } }

    before { sign_in_via_form(email: player.email) }

    it "answers 404 or 405 to a real GET request and calculates nothing" do
      get "/parties/#{party.id}/character_preview", params: { race_id: race.id, job_id: job.id }

      expect(response).to have_http_status(:not_found).or have_http_status(:method_not_allowed)
      expect(response.body).not_to include("characteristics")
    end
  end
end
