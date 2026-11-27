require "rails_helper"

# Acceptance specs for Trello TUSAgpFb (screen of the creation of a sheet,
# steps 1 and 2), criterion 5: planche "Création de fiche", design system
# only, texts from fr.yml, real interactive elements with an accessible name,
# stepper announcing the current step.
# Not automatable here (manual audit of the reviewer / the client): 44 px targets,
# 4.5:1 contrast, visible focus ring and focus order, the live update of the
# preview in a browser.
# Contract: spec/support/character_creation_screen_helpers.rb.
RSpec.describe "Character creation screen: audit", type: :request do
  include_context "table de création de fiche"

  before { sign_in_as(player) }

  let(:steps_queries) { [ { step: 1, race_id: race.id }, { step: 2, race_id: race.id, job_id: job.id } ] }

  def each_step
    steps_queries.each do |query|
      open_screen(party, **query)
      expect(response).to have_http_status(:ok)
      yield page_doc, query[:step]
    end
  end

  describe "criterion 5: texts of config/locales/fr.yml" do
    it "shows the labels of the planche, each one present in fr.yml" do
      expected = [ "Créez votre personnage", "Aperçu de la fiche", "Compétence raciale", "Continuer", "Plus tard",
                   *CharacterCreationScreenHelpers::STEP_NAMES, *CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.values ]
      open_screen(party, race_id: race.id, job_id: job.id)

      expected.each do |label|
        expect(page_text).to include(label)
        expect(locale_values.any? { |value| value.include?(label) }).to be(true), "« #{label} » is not in fr.yml"
      end
    end

    it "shows « Compétence de métier » and « Retour » at step 2, both present in fr.yml" do
      open_screen(party, step: 2, race_id: race.id, job_id: job.id)

      [ "Compétence de métier", "Retour" ].each do |label|
        expect(page_text).to include(label)
        expect(locale_values.any? { |value| value.include?(label) }).to be(true), "« #{label} » is not in fr.yml"
      end
    end

    it "takes every text of the steps, the stepper and the preview from fr.yml (data and numbers aside)" do
      each_step do |doc, step|
        zones = [ doc.at_css("main"), preview_panel(doc), stepper(doc) ].compact

        expect(zones.size).to eq(3), "main, stepper or preview panel missing at step #{step}"
        unknown = zones.flat_map { |zone| unlocalized_texts(zone, data_values) }.uniq
        expect(unknown).to be_empty, "texts absent from fr.yml at step #{step}: #{unknown.inspect}"
      end
    end

    it "uses design system classes only: no inline style nor literal colour in the steps and the preview" do
      each_step do |doc, _step|
        [ doc.at_css("main"), preview_panel(doc) ].compact.each do |zone|
          expect(zone.to_html).not_to match(/\sstyle=/)
          expect(zone.to_html).not_to match(/#[0-9a-fA-F]{3,8}\b|(?:rgb|hsl)a?\(/)
        end
      end
    end
  end

  describe "criterion 5: stepper announcing the current step" do
    it "is a navigation named « Étapes de création » listing the four steps in order" do
      each_step do |doc, _step|
        nav = stepper(doc)
        expect(nav).not_to be_nil
        positions = CharacterCreationScreenHelpers::STEP_NAMES.map { |name| nav.text.index(name) }
        expect(positions).to all(be_present)
        expect(positions).to eq(positions.sort)
      end
    end

    it "marks exactly the current step with aria-current=\"step\"" do
      each_step do |doc, step|
        current = stepper(doc)&.css("[aria-current='step']").to_a

        expect(current.size).to eq(1)
        expect(current.first.text.squish).to include(CharacterCreationScreenHelpers::STEP_NAMES[step - 1])
      end
    end
  end

  describe "criterion 5: real interactive elements with an accessible name" do
    it "makes every race and job choice a native button or radio, exposing its selected state" do
      each_step do |doc, step|
        field = step == 1 ? "race_id" : "job_id"
        controls = doc.css("button[name='#{field}'], input[type='radio'][name='#{field}']")

        expect(controls).not_to be_empty
        controls.each do |control|
          expect(control.name == "input" || control.key?("aria-pressed")).to be(true), "#{control.to_html[0, 80]} exposes no state"
          expect(accessible_name(doc, control)).to be_present
        end
      end
    end

    it "gives an accessible name to every link, button and field of the page" do
      each_step do |doc, step|
        nameless = interactive_nodes(doc).select { |node| accessible_name(doc, node).blank? }

        expect(nameless.map { |node| node.to_html[0, 100] }).to be_empty, "nameless controls at step #{step}"
      end
    end

    it "uses no fake control: no onclick, no positive tabindex, no role=button on a non-button" do
      each_step do |doc, _step|
        expect(doc.css("[onclick]")).to be_empty
        expect(doc.css("[tabindex]").select { |node| node["tabindex"].to_i.positive? }).to be_empty
        expect(doc.css("[role='button']:not(button)")).to be_empty
        expect(doc.css("div[tabindex], span[tabindex], li[tabindex]").reject { |node| node["tabindex"] == "-1" }).to be_empty
      end
    end

    it "has a single level-one heading « Créez votre personnage » and names the preview panel" do
      each_step do |doc, _step|
        expect(doc.css("h1").map { |node| node.text.squish }).to eq([ "Créez votre personnage" ])
        expect(preview_panel(doc)).not_to be_nil
      end
    end

    it "states the step in a sentence « Étape N sur 4 »" do
      each_step do |doc, step|
        expect(doc.text.squish).to include("Étape #{step} sur 4")
      end
    end
  end
end
