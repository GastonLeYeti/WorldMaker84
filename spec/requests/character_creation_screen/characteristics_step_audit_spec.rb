require "rails_helper"

# Acceptance specs for Trello UqBWKWQf (screen of the creation of a sheet,
# step 3 « Caractéristiques »), criterion 5: planche CreationPersonnageEtapes
# (step 3), texts from fr.yml, design system only, real + / − buttons named
# with their characteristic, remaining points announced in a live region.
# Not automatable here (manual audit of the reviewer / the client): 44 px
# targets, 4.5:1 contrast, visible focus, the announcement by a real screen
# reader.
# Contract: spec/support/character_creation_step_three_helpers.rb.
RSpec.describe "Character creation screen: characteristics step audit", type: :request do
  include_context "table de création de fiche"
  include CharacterCreationStepThreeHelpers

  let(:spread) { { dexterity: 2, wisdom: 1 } }

  before do
    sign_in_as(player)
    open_screen(party, step: 3, race_id: race.id, job_id: job.id, points: spread)
  end

  let(:doc) { page_doc }

  describe "criterion 5: blocks, hierarchy and labels of the planche, from config/locales/fr.yml" do
    it "renders step 3, current in the stepper and stated « Étape 3 sur 4 »" do
      expect(response).to have_http_status(:ok)
      current = stepper(doc)&.css("[aria-current='step']").to_a

      expect(current.size).to eq(1)
      expect(current.first.text.squish).to include("Caractéristiques")
      expect(doc.text.squish).to include("Étape 3 sur 4")
    end

    it "titles the step with a level-two heading « Répartition des caractéristiques », under the single h1" do
      expect(doc.css("h1").map { |node| node.text.squish }).to eq([ "Créez votre personnage" ])
      expect(doc.css("main h2").map { |node| node.text.squish }).to include("Répartition des caractéristiques")
    end

    it "states the rule of the planche: six free points, a spread point can be taken back without going below zero" do
      expect(page_text).to include("Six points libres", "Un point réparti peut être repris, sans descendre sous zéro")
    end

    it "shows the labels of the planche, each one present in fr.yml" do
      labels = [ "Répartition des caractéristiques", "Un point réparti peut être repris, sans descendre sous zéro",
                 "points sur 6 à répartir", "Retour", "Continuer", "Aperçu de la fiche",
                 *CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.values ]

      labels.each do |label|
        expect(page_text).to include(label)
        expect(locale_values.any? { |value| value.gsub(/%\{\w+\}/, "6").include?(label) }).to be(true), "« #{label} » is not in fr.yml"
      end
    end

    it "takes every text of the main area, the stepper and the preview from fr.yml (data and numbers aside)" do
      zones = [ doc.at_css("main"), preview_panel(doc), stepper(doc) ].compact

      expect(zones.size).to eq(3)
      unknown = zones.flat_map { |zone| unlocalized_texts(zone, data_values) }.uniq
      expect(unknown).to be_empty, "texts absent from fr.yml: #{unknown.inspect}"
    end

    it "uses design system classes only: no inline style nor literal colour" do
      [ doc.at_css("main"), preview_panel(doc) ].compact.each do |zone|
        expect(zone.to_html).not_to match(/\sstyle=/)
        expect(zone.to_html).not_to match(/#[0-9a-fA-F]{3,8}\b|(?:rgb|hsl)a?\(/)
      end
    end

    it "shows each of the six characteristics with its total and its decomposition Base · Race · Métier · Points" do
      CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.each do |key, name|
        text = allocation_text(doc, key)
        expect(text).to include(name)
        expect(text).to match(/Base\s*10.*Race.*Métier.*Points/m)
      end
      expect(allocation_text(doc, :dexterity)).to match(standalone_number(15))
      expect(allocation_text(doc, :dexterity)).to match(decomposition_pattern(race: 3, job: 0, points: 2))
    end

    it "shows no hit points nor defence value" do
      expect(page_text).not_to match(/\bPV\b|points de vie|défense/i)
    end
  end

  describe "criterion 5: real + / − buttons named with their characteristic, counter announced" do
    it "makes each + / − control a real <button>, named « Ajouter un point en <Nom> » / « Retirer un point en <Nom> »" do
      CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.each_key do |key|
        %i[add remove].each do |direction|
          control = point_control(doc, key, direction)
          expect(control.name).to eq("button")
          expect(allocation_tile(doc, key).css("button")).to include(control)
        end
      end
    end

    it "makes an enabled + / − button name its characteristic in points[<key>] with the new number of points" do
      { [ :dexterity, :add ] => "3", [ :dexterity, :remove ] => "1", [ :strength, :add ] => "1" }.each do |(key, direction), value|
        control = point_control(doc, key, direction)
        expect([ control["name"], control["value"] ]).to eq([ "points[#{key}]", value ])
      end
    end

    it "announces the remaining points « 3 points sur 6 à répartir » in a live region" do
      regions = live_regions(doc)

      expect(regions).not_to be_empty
      expect(regions.map { |node| node.text.squish }).to include(a_string_matching(/(?<!\d)3 points sur 6 à répartir/))
      expect(regions.select { |node| node.text.include?("à répartir") }).to all(satisfy { |node| readable_by_screen_reader?(node) })
    end

    it "gives an accessible name to every link, button and field of the page" do
      nameless = interactive_nodes(doc).select { |node| accessible_name(doc, node).blank? }

      expect(nameless.map { |node| node.to_html[0, 100] }).to be_empty
    end

    it "uses no fake control: no onclick, no positive tabindex, no role=button on a non-button" do
      expect(doc.css("[onclick]")).to be_empty
      expect(doc.css("[tabindex]").select { |node| node["tabindex"].to_i.positive? }).to be_empty
      expect(doc.css("[role='button']:not(button)")).to be_empty
      expect(doc.css("div[tabindex], span[tabindex], li[tabindex]").reject { |node| node["tabindex"] == "-1" }).to be_empty
    end
  end
end
