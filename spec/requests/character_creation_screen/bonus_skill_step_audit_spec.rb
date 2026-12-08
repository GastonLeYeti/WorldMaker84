require "rails_helper"

# Acceptance specs for Trello DTjk102F (screen of the creation of a sheet,
# step 4 « Compétence bonus »), criterion 6: planche CreationPersonnageEtapes
# (step 4), texts from fr.yml, design system only, real controls with an
# accessible name. The 20 names of the planche pool are a hypothesis: the pool
# shown is the Skill table, nothing else. Not automatable here (manual audit of the reviewer / the client): 44 px targets, 4.5:1 contrast, visible focus,
# reading of the disabled state by a real screen reader.
# Contract: spec/support/character_creation_step_four_helpers.rb.
RSpec.describe "Character creation screen: bonus skill step audit", type: :request do
  include_context "étape compétence bonus"

  let!(:acquired) { create(:skill, name: "perception") }

  before do
    sign_in_as(player)
    open_step4(bonus: stealth)
  end

  let(:doc) { page_doc }

  def step4_data_values = data_values + Skill.pluck(:name) + [ seer.name, seer.own_skill, ranger.name, ranger.own_skill ]

  describe "criterion 6: blocks, hierarchy and labels of the planche, from config/locales/fr.yml" do
    it "renders step 4, current in the stepper and stated « Étape 4 sur 4 »" do
      current = stepper(doc)&.css("[aria-current='step']").to_a

      expect(current.size).to eq(1)
      expect(current.first.text.squish).to include("Compétence bonus")
      expect(doc.text.squish).to include("Étape 4 sur 4")
    end

    it "titles the step with a level-two heading « Compétence bonus », under the single h1" do
      expect(doc.css("h1").map { |node| node.text.squish }).to eq([ "Créez votre personnage" ])
      expect(doc.css("main h2").map { |node| node.text.squish }).to include("Compétence bonus")
    end

    it "states the rule of the planche: one skill from a pool common to every universe, distinct from the racial and the job skill" do
      expect(page_text).to include("Ce pool est commun à tous les univers",
                                   "Choisissez une seule compétence, distincte de votre compétence raciale et de votre compétence de métier")
    end

    it "takes the labels of the step from fr.yml" do
      [ "Compétence bonus", CharacterCreationStepFourHelpers::CREATE_LABEL, CharacterCreationStepFourHelpers::RACIAL_REASON,
        CharacterCreationStepFourHelpers::JOB_REASON, "Raciale", "Bonus" ].each do |label|
        expect(locale_values.any? { |value| value.gsub(/%\{\w+\}/, "").include?(label) }).to be(true), "« #{label} » is not in fr.yml"
      end
    end

    it "takes every text of the main area, the stepper and the summary from fr.yml (data and numbers aside)" do
      zones = [ doc.at_css("main"), summary_panel(doc), stepper(doc) ].compact

      expect(zones.size).to eq(3)
      unknown = zones.flat_map { |zone| unlocalized_texts(zone, step4_data_values) }.uniq
      expect(unknown).to be_empty, "texts absent from fr.yml: #{unknown.inspect}"
    end

    it "uses design system classes only: no inline style nor literal colour" do
      [ doc.at_css("main"), summary_panel(doc) ].compact.each do |zone|
        expect(zone.to_html).not_to match(/\sstyle=/)
        expect(zone.to_html).not_to match(/#[0-9a-fA-F]{3,8}\b|(?:rgb|hsl)a?\(/)
      end
    end

    it "shows no hit points nor defence value (hypotheses of the planche)" do
      expect(page_text).not_to match(/\bPV\b|points de vie|défense/i)
    end
  end

  describe "criterion 6: real controls, accessible names, disabled state readable" do
    it "makes each pool choice a real <button> or radio input" do
      Skill.find_each do |skill|
        expect(%w[button input]).to include(bonus_choice(doc, skill).name)
      end
    end

    it "makes « Créer ma fiche » a real submit control" do
      submitter = enabled_create_submitter(doc, party)

      expect(submitter).not_to be_nil
      expect(accessible_name(doc, submitter)).to eq(CharacterCreationStepFourHelpers::CREATE_LABEL)
    end

    it "keeps the name and the reason of a disabled choice readable by a screen reader (never aria-hidden)" do
      control = bonus_choice(doc, acquired)

      expect(readable_by_screen_reader?(control)).to be(true)
      expect(spoken_text(doc, control)).to include("perception", CharacterCreationStepFourHelpers::RACIAL_REASON)
    end

    it "gives an accessible name to every link, button and field of the page" do
      nameless = interactive_nodes(doc).select { |node| accessible_name(doc, node).blank? }

      expect(nameless.map { |node| node.to_html[0, 100] }).to be_empty
    end

    it "uses no fake control: no onclick, no positive tabindex, no role=button on a non-button" do
      expect(doc.css("[onclick]")).to be_empty
      expect(doc.css("[tabindex]").select { |node| node["tabindex"].to_i.positive? }).to be_empty
      expect(doc.css("[role='button']:not(button)")).to be_empty
    end

    it "sends only the known fields from the screen" do
      expect(screen_field_names(doc, party)).to all(match(CharacterCreationScreenHelpers::ALLOWED_FIELDS))
    end
  end
end
