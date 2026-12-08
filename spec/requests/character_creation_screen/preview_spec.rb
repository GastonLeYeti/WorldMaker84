require "rails_helper"

# Acceptance specs for Trello TUSAgpFb (screen of the creation of a sheet,
# steps 1 and 2), criterion 3: the "Aperçu de la fiche" shows the values of
# the server computation (Rules::CharacterSheet), with their decomposition,
# and the screen never sends a value computed by the browser.
# Contract: spec/support/character_creation_screen_helpers.rb.
RSpec.describe "Character creation screen: preview of the sheet", type: :request do
  include_context "table de création de fiche"

  before { sign_in_as(player) }

  def open_with_choices(**extra) = open_screen(party, step: 2, race_id: race.id, job_id: job.id, **extra)

  def characteristic_text(key) = preview_characteristic(page_doc, key)&.text.to_s.squish

  describe "criterion 3: race Dextérité +3 and job Charisme −1 show Dextérité 13 and Charisme 9, decomposed, from the server computation" do
    it "shows Dextérité 13 decomposed as Base 10 · Race +3 · Métier 0 · Points 0" do
      open_with_choices

      expect(response).to have_http_status(:ok)
      text = characteristic_text(:dexterity)
      expect(text).to include("Dextérité")
      expect(text).to match(standalone_number(13))
      expect(text).to match(decomposition_pattern(race: 3, job: 0))
    end

    it "shows Charisme 9 decomposed as Base 10 · Race 0 · Métier −1 · Points 0" do
      open_with_choices

      text = characteristic_text(:charisma)
      expect(text).to include("Charisme")
      expect(text).to match(standalone_number(9))
      expect(text).to match(decomposition_pattern(race: 0, job: -1))
    end

    it "shows the six characteristics in the preview, the untouched ones at 10" do
      open_with_choices

      CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.each do |key, name|
        expect(characteristic_text(key)).to include(name)
      end
      %i[strength constitution intelligence wisdom].each do |key|
        expect(characteristic_text(key)).to match(standalone_number(10))
      end
    end

    it "keeps the preview visible at step 1 too, inside the panel « Aperçu de la fiche »" do
      open_screen(party, step: 1, race_id: race.id, job_id: job.id)

      expect(preview_panel(page_doc)).not_to be_nil
      expect(characteristic_text(:dexterity)).to match(standalone_number(13))
    end

    it "displays the value returned by Rules::CharacterSheet, not one recomputed elsewhere" do
      allow(Rules::CharacterSheet).to receive(:call).and_wrap_original do |original, **arguments|
        sheet = original.call(**arguments)
        sheet.with(characteristics: sheet.characteristics.merge(dexterity: sheet.characteristics[:dexterity].merge(total: 42)))
      end

      open_with_choices

      expect(Rules::CharacterSheet).to have_received(:call).at_least(:once)
      expect(characteristic_text(:dexterity)).to match(standalone_number(42))
      expect(characteristic_text(:dexterity)).not_to match(standalone_number(13))
    end

    it "ignores totals or characteristics forged in the query" do
      open_with_choices("dexterity" => 99, "total" => 99, "characteristics" => { "dexterity" => { "total" => 99 } })

      expect(characteristic_text(:dexterity)).to match(standalone_number(13))
      expect(page_text).not_to match(standalone_number(99))
    end
  end

  describe "criterion 3: the browser sends only choices, never a computed value" do
    it "exposes no field other than the choices (race, job, step) to send at step 1" do
      open_screen(party, race_id: race.id, job_id: job.id)

      names = screen_field_names(page_doc, party)
      expect(names).to include("race_id")
      expect(names.grep_v(CharacterCreationScreenHelpers::ALLOWED_FIELDS)).to be_empty
    end

    it "exposes no field other than the choices (race, job, step) to send at step 2" do
      open_with_choices

      names = screen_field_names(page_doc, party)
      expect(names).to include("job_id")
      expect(names.grep_v(CharacterCreationScreenHelpers::ALLOWED_FIELDS)).to be_empty
    end

    it "keeps the race chosen at step 1 when the job is chosen at step 2" do
      open_screen(party, step: 2, race_id: race.id)
      doc = page_doc
      carried = doc.css("input[name='race_id']").map { |input| input["value"] }
      form_actions = doc.css("button[name='job_id'], input[name='job_id']").filter_map { |node| node.ancestors("form").first }

      expect(carried).to include(race.id.to_s)
      expect(form_actions).not_to be_empty
      form_actions.each { |form| expect(form.at_css("input[name='race_id'][value='#{race.id}']")).not_to be_nil }
    end
  end
end
