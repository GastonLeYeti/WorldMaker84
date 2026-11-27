require "rails_helper"

# Acceptance specs for Trello TUSAgpFb (screen of the creation of a sheet,
# steps 1 and 2), criteria 2 and 4.
# Contract: spec/support/character_creation_screen_helpers.rb.
RSpec.describe "Character creation screen: race and job steps", type: :request do
  include_context "table de création de fiche"

  before { sign_in_as(player) }

  describe "criterion 2: a universe with 6 races and 25 jobs shows only them, with modifiers and own skill, chosen independently" do
    # Five more races and twenty-four more jobs: 6 races and 25 jobs in the universe of the table.
    let!(:other_races) do
      Array.new(5) { |i| create(:race, universe: universe, name: "Race #{i + 2}", own_skill: "Talent racial #{i + 2}", wisdom_modifier: 1, intelligence_modifier: -2) }
    end
    let!(:other_jobs) do
      Array.new(24) { |i| create(:job, universe: universe, name: "Métier #{i + 2}", own_skill: "Savoir-faire #{i + 2}", strength_modifier: 2, constitution_modifier: -1) }
    end
    let!(:mixed_race) do
      other_races.first.tap { |r| r.update!(name: "Nain des Galeries", constitution_modifier: 2, charisma_modifier: -1, wisdom_modifier: 0, intelligence_modifier: 0) }
    end
    let(:all_races) { [ race, *other_races ] }
    let(:all_jobs) { [ job, *other_jobs ] }

    it "offers at step 1 exactly the 6 races of the universe of the table, none of another universe" do
      open_screen(party)

      expect(response).to have_http_status(:ok)
      expect(offered_ids(page_doc, "race_id")).to eq(all_races.map(&:id).sort)
      expect(response.body).not_to include(foreign_race.name)
    end

    it "offers at step 2 exactly the 25 jobs of the universe of the table, none of another universe" do
      open_screen(party, step: 2, race_id: race.id)

      expect(response).to have_http_status(:ok)
      expect(offered_ids(page_doc, "job_id")).to eq(all_jobs.map(&:id).sort)
      expect(response.body).not_to include(foreign_job.name)
    end

    it "shows on each race its name, its bonus and its malus, and « Compétence raciale » with its own skill" do
      open_screen(party)
      doc = page_doc

      all_races.each do |record|
        body = choice_body(doc, choice_for(doc, record)).text.squish
        expect(body).to include(record.name, "Compétence raciale", record.own_skill)
      end
      mixed = choice_body(doc, choice_for(doc, mixed_race)).text.squish
      expect(mixed).to match(/Constitution\s*\+2/)
      expect(mixed).to match(/Charisme\s*#{CharacterCreationScreenHelpers::MINUS}1/)
      expect(choice_body(doc, choice_for(doc, race)).text.squish).to match(/Dextérité\s*\+3/)
    end

    it "shows on each job its name, its bonus and its malus, and « Compétence de métier » with its own skill" do
      open_screen(party, step: 2, race_id: race.id)
      doc = page_doc

      all_jobs.each do |record|
        body = choice_body(doc, choice_for(doc, record)).text.squish
        expect(body).to include(record.name, "Compétence de métier", record.own_skill)
      end
      expect(choice_body(doc, choice_for(doc, other_jobs.first)).text.squish).to match(/Force\s*\+2.*Constitution\s*#{CharacterCreationScreenHelpers::MINUS}1|Constitution\s*#{CharacterCreationScreenHelpers::MINUS}1.*Force\s*\+2/)
      expect(choice_body(doc, choice_for(doc, job)).text.squish).to match(/Charisme\s*#{CharacterCreationScreenHelpers::MINUS}1/)
    end

    it "offers the same 25 jobs, none disabled, whatever the race chosen" do
      [ race, mixed_race ].each do |chosen|
        open_screen(party, step: 2, race_id: chosen.id)
        doc = page_doc

        expect(offered_ids(doc, "job_id")).to eq(all_jobs.map(&:id).sort)
        expect(doc.css("button[name='job_id'][disabled], input[name='job_id'][disabled]")).to be_empty
      end
    end

    it "accepts any combination: each race with each job is shown selected in the preview" do
      [ race, mixed_race ].product([ job, other_jobs.last ]).each do |chosen_race, chosen_job|
        open_screen(party, step: 2, race_id: chosen_race.id, job_id: chosen_job.id)
        doc = page_doc

        expect(response).to have_http_status(:ok)
        expect(selected?(choice_for(doc, chosen_job))).to be(true)
        expect(preview_panel(doc)&.text.to_s).to include(chosen_race.name, chosen_job.name)
      end
    end

    it "marks the chosen race as selected at step 1" do
      open_screen(party, race_id: mixed_race.id)
      doc = page_doc

      expect(selected?(choice_for(doc, mixed_race))).to be(true)
      expect(selected?(choice_for(doc, race))).to be(false)
    end
  end

  describe "criterion 4: two races of the same name from different source universes keep their origin badge and are chosen separately; no PV nor défense" do
    let(:brume) { create(:universe, name: "Brumeval") }
    let(:givre) { create(:universe, name: "Givremont") }
    let!(:human_a) { create(:race, universe: universe, source_universe: brume, name: "Humain", dexterity_modifier: 2, own_skill: "Débrouille") }
    let!(:human_b) { create(:race, universe: universe, source_universe: givre, name: "Humain", strength_modifier: 2, own_skill: "Endurance du froid") }

    it "offers both « Humain » as two distinct choices" do
      open_screen(party)

      expect(offered_ids(page_doc, "race_id")).to include(human_a.id, human_b.id)
    end

    it "carries on each « Humain » the badge of its own source universe, so their accessible names differ" do
      open_screen(party)
      doc = page_doc
      body_a = choice_body(doc, choice_for(doc, human_a))
      body_b = choice_body(doc, choice_for(doc, human_b))

      expect(body_a.to_html).to include(brume.name)
      expect(body_a.to_html).not_to include(givre.name)
      expect(body_b.to_html).to include(givre.name)
      expect(body_b.to_html).not_to include(brume.name)
      expect(accessible_name(doc, choice_for(doc, human_a))).not_to eq(accessible_name(doc, choice_for(doc, human_b)))
    end

    it "selects each « Humain » separately, the preview following the one chosen" do
      open_screen(party, step: 2, race_id: human_a.id, job_id: job.id)
      expect(preview_characteristic(page_doc, :dexterity)&.text.to_s.squish).to match(standalone_number(12))
      expect(preview_characteristic(page_doc, :strength)&.text.to_s.squish).to match(standalone_number(10))

      open_screen(party, step: 2, race_id: human_b.id, job_id: job.id)
      expect(preview_characteristic(page_doc, :strength)&.text.to_s.squish).to match(standalone_number(12))
      expect(preview_characteristic(page_doc, :dexterity)&.text.to_s.squish).to match(standalone_number(10))
    end

    it "shows no hit points nor defence value, at either step" do
      [ {}, { step: 2, race_id: human_a.id, job_id: job.id } ].each do |query|
        open_screen(party, **query)

        expect(response).to have_http_status(:ok)
        expect(page_text).not_to match(/\bPV\b|points de vie|défense/i)
      end
    end
  end
end
