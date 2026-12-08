require "rails_helper"

# Acceptance specs for Trello Hms0KlC7 (saved creation of a player sheet),
# criterion 4: a pool skill whose name equals the racial or the job skill of
# the sheet is "already acquired" and is refused as bonus skill, even by a
# forged request. The comparison ignores case, leading/trailing spaces and
# accents. The case "race and job carry the same skill" is [À VALIDER]: not
# tested here, no behaviour assumed.
#
# Contract fixed by the acceptance specs (the ticket leaves the names free):
# - route `POST /parties/:party_id/characters` (JSON), handled by an authorized
#   action; the party is loaded through the PartyPolicy scope;
# - parameters: `race_id`, `job_id`, `bonus_skill_id`, `points[<characteristic>]`
#   (strength, dexterity, constitution, intelligence, wisdom, charisma);
# - success: 201 and one Character owned by the signed-in account;
# - refusal of an already acquired bonus skill: 422 with a JSON body
#   `{ "errors": { "bonus_skill": [ "<plain message>", ... ] } }` (the message
#   comes from config/locales/fr.yml, never a "translation missing"), and no
#   Character written.
RSpec.describe "Creation of a sheet: bonus skill already acquired", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let!(:player) { create_account.tap { |account| join(party, account, player_role) } }
  let(:racial_skill) { "Perception" }
  let(:job_skill) { "Tracking" }
  let!(:race) { create(:race, universe: party.universe, own_skill: racial_skill) }
  let!(:job) { create(:job, universe: party.universe, own_skill: job_skill) }
  let!(:harmless_skill) { create(:skill, name: "Climbing") }

  before { sign_in_via_form(email: player.email) }

  def create_sheet(bonus_skill)
    post "/parties/#{party.id}/characters",
         params: { name: "Aldra", race_id: race.id, job_id: job.id, bonus_skill_id: bonus_skill.id,
                   points: { strength: 2, dexterity: 2, constitution: 2,
                             intelligence: 0, wisdom: 0, charisma: 0 } },
         as: :json
  end

  def error_messages = response.parsed_body.dig("errors", "bonus_skill")

  # The refusal must come from the skill alone: the very same player, with the
  # same race, job and points, is served once the bonus skill differs.
  def expect_refused_then_served_with_another_skill(duplicate)
    expect { create_sheet(duplicate) }.not_to change(Character, :count)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(error_messages).to be_present
    expect(error_messages.join(" ")).not_to match(/translation missing/i)

    expect { create_sheet(harmless_skill) }.to change(Character, :count).by(1)
    expect(response).to have_http_status(:created)
    expect(Character.last).to have_attributes(user_id: player.id, party_id: party.id, bonus_skill_id: harmless_skill.id)
  end

  describe "a pool skill with the same name as the racial skill" do
    it "refuses the identical name" do
      expect_refused_then_served_with_another_skill(create(:skill, name: "Perception"))
    end

    it "refuses a name that only differs by case (« perception » for « Perception »)" do
      expect_refused_then_served_with_another_skill(create(:skill, name: "perception"))
    end

    it "refuses a name with leading and trailing spaces (« Perception   » for « Perception »)" do
      expect_refused_then_served_with_another_skill(create(:skill, name: "  Perception   "))
    end

    it "refuses a name that only differs by accents (« Pérception » for « Perception »)" do
      expect_refused_then_served_with_another_skill(create(:skill, name: "Pérception"))
    end

    it "refuses a name that combines case, spaces and accents (« PÉRCEPTION  »)" do
      expect_refused_then_served_with_another_skill(create(:skill, name: " PÉRCEPTION  "))
    end

    context "when the racial skill carries the accent and the spaces itself" do
      let(:racial_skill) { "  Équitation " }

      it "refuses « equitation » (« Équitation » face à « equitation » is a duplicate)" do
        expect_refused_then_served_with_another_skill(create(:skill, name: "equitation"))
      end

      it "refuses « EQUITATION »" do
        expect_refused_then_served_with_another_skill(create(:skill, name: "EQUITATION"))
      end
    end
  end

  describe "a pool skill with the same name as the job skill" do
    it "refuses the identical name" do
      expect_refused_then_served_with_another_skill(create(:skill, name: "Tracking"))
    end

    it "refuses a name that differs by case, spaces and accents (« TRÂCKING » for « Tracking »)" do
      expect_refused_then_served_with_another_skill(create(:skill, name: "  TRÂCKING "))
    end
  end

  describe "a pool skill whose name is different" do
    it "creates the sheet with a clearly different name" do
      expect { create_sheet(harmless_skill) }.to change(Character, :count).by(1)
      expect(response).to have_http_status(:created)
    end

    it "creates the sheet when the name only contains the racial name (« Perception fine »)" do
      near = create(:skill, name: "Perception fine")

      expect { create_sheet(near) }.to change(Character, :count).by(1)
      expect(response).to have_http_status(:created)
    end

    it "creates the sheet when the name is a different word (« Perceptions » is not « Perception »)" do
      other = create(:skill, name: "Perceptions")

      expect { create_sheet(other) }.to change(Character, :count).by(1)
      expect(response).to have_http_status(:created)
    end
  end
end
