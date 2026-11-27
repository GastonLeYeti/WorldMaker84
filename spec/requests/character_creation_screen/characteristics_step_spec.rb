require "rails_helper"

# Acceptance specs for Trello UqBWKWQf (screen of the creation of a sheet,
# step 3 « Caractéristiques »), criteria 1 to 4 and the access of step 3.
# Contract: spec/support/character_creation_screen_helpers.rb and
# spec/support/character_creation_step_three_helpers.rb.
RSpec.describe "Character creation screen: characteristics step", type: :request do
  include_context "table de création de fiche"
  include CharacterCreationStepThreeHelpers

  # Race +2 Force and job +1 Force (criterion 3); a second job +2 Dextérité −1 Force (criterion 4).
  let!(:orc) { create(:race, universe: universe, name: "Orc", strength_modifier: 2, own_skill: "Peau épaisse") }
  let!(:smith) { create(:job, universe: universe, name: "Forgeron", strength_modifier: 1, own_skill: "Gemmes de forge") }
  let!(:archer) { create(:job, universe: universe, name: "Archer", dexterity_modifier: 2, strength_modifier: -1, own_skill: "Tir précis") }

  def open_step3(points = {}, **extra)
    query = { step: 3, race_id: orc.id, job_id: smith.id, **extra }
    query[:points] = points if points.any?
    open_screen(party, **query)
  end

  def current_step_name(doc) = stepper(doc)&.css("[aria-current='step']")&.first&.text.to_s.squish

  def total_shown_points(doc)
    CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.keys.sum { |key| shown_points(allocation_text(doc, key)).to_i }
  end

  # Every points hash given to the server computation during the request.
  def spy_on_sheet_points
    calls = []
    allow(Rules::CharacterSheet).to receive(:call).and_wrap_original do |original, **arguments|
      calls << arguments.fetch(:points, {})
      original.call(**arguments)
    end
    calls
  end

  # The access examples sign in their own account (or none).
  before { |example| sign_in_as(player) unless example.metadata[:own_account] }

  describe "criterion 1: with 5 points spread, the player stays at step 3, « Continuer » is disabled and the reason « 1 point restant à répartir » is written next to it" do
    let(:five_points) { { strength: 3, dexterity: 2 } }

    it "disables « Continuer » at step 3 while 1 point remains" do
      open_step3(five_points)

      expect(response).to have_http_status(:ok)
      expect(current_step_name(page_doc)).to include("Caractéristiques")
      expect(disabled_control?(control_named(page_doc, "Continuer"))).to be(true)
    end

    it "writes « 1 point restant à répartir » in the footer of « Continuer », readable by a screen reader" do
      open_step3(five_points)
      doc = page_doc
      continue = control_named(doc, "Continuer")
      footer = continue.ancestors("footer").first || continue.parent.parent
      reason = element_with_text(footer, "1 point restant à répartir")

      expect(reason).not_to be_nil, "« 1 point restant à répartir » is not next to « Continuer »"
      expect(readable_by_screen_reader?(reason)).to be(true)
    end

    it "takes the reason from config/locales/fr.yml" do
      expect(locale_values.any? { |value| value.include?("point restant à répartir") }).to be(true)
    end

    it "keeps the player at step 3 when step 4 is asked for with 1 point left (forged URL)" do
      open_step3(five_points, step: 4)

      expect(response).to have_http_status(:ok)
      expect(current_step_name(page_doc)).to include("Caractéristiques")
      expect(page_text).to include("Étape 3 sur 4", "1 point restant à répartir")
      expect(disabled_control?(control_named(page_doc, "Continuer"))).to be(true)
    end

    it "writes the remaining count in the reason with no point spread yet (6 points left)" do
      open_step3

      expect(disabled_control?(control_named(page_doc, "Continuer"))).to be(true)
      expect(page_text).to match(/(?<!\d)6 points? restants? à répartir/)
    end
  end

  describe "criterion 2: with 6 points spread, a seventh point or a point removed below 0 is impossible; the spread total stays 6, never negative" do
    let(:six_points) { { strength: 3, dexterity: 2, wisdom: 1 } }

    it "disables the six « Ajouter un point en … » buttons once 6 points are spread" do
      open_step3(six_points)
      doc = page_doc

      CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.each_key do |key|
        control = point_control(doc, key, :add)
        expect(control.name).to eq("button")
        expect(control.key?("disabled")).to be(true), "the add button of #{key} is enabled with 6 points spread"
      end
    end

    it "disables « Retirer un point en … » on a characteristic at 0 point, not on one holding points" do
      open_step3(six_points)
      doc = page_doc

      %i[constitution intelligence charisma].each do |key|
        expect(point_control(doc, key, :remove).key?("disabled")).to be(true), "the remove button of #{key} is enabled at 0 point"
      end
      %i[strength dexterity wisdom].each do |key|
        expect(disabled_control?(point_control(doc, key, :remove))).to be(false)
      end
    end

    it "disables « Retirer un point en … » everywhere when nothing is spread, and keeps « Ajouter » enabled" do
      open_step3
      doc = page_doc

      CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.each_key do |key|
        expect(point_control(doc, key, :remove).key?("disabled")).to be(true)
        expect(disabled_control?(point_control(doc, key, :add))).to be(false)
      end
    end

    it "shows a spread total of 6 and 0 point left, with no negative value" do
      open_step3(six_points)
      doc = page_doc

      expect(total_shown_points(doc)).to eq(6)
      expect(live_regions(doc).map { |node| node.text.squish }.join(" ")).to match(/(?<![\d+#{CharacterCreationScreenHelpers::MINUS}-])0 point/)
      expect(doc.at_css("main").text).not_to match(/Points\s*[#{CharacterCreationScreenHelpers::MINUS}-]\d/)
    end

    it "never displays nor computes a seventh point forged in the query" do
      calls = spy_on_sheet_points
      open_step3({ strength: 4, dexterity: 2, wisdom: 1 })
      doc = page_doc

      expect(response).to have_http_status(:ok)
      expect(total_shown_points(doc)).to be <= 6
      expect(calls).to all(satisfy { |points| points.values.sum <= 6 })
      expect(live_regions(doc).text).not_to match(/[#{CharacterCreationScreenHelpers::MINUS}-]\d/)
    end

    it "never displays nor computes a negative point forged in the query" do
      calls = spy_on_sheet_points
      open_step3({ constitution: -1, strength: 3 })
      doc = page_doc

      expect(response).to have_http_status(:ok)
      expect(shown_points(allocation_text(doc, :constitution))).to eq(0)
      expect(shown_points(preview_characteristic(doc, :constitution)&.text.to_s.squish)).to eq(0)
      expect(calls).to all(satisfy { |points| points.values.none?(&:negative?) })
      expect(page_text).not_to match(/Points\s*[#{CharacterCreationScreenHelpers::MINUS}-]\d/)
    end

    it "answers the screen, without error, to points that are not whole numbers" do
      calls = spy_on_sheet_points
      get "#{screen_path(party, step: 3, race_id: orc.id, job_id: smith.id)}&points[strength]=abc&points[dexterity][]=2&points[wisdom]=1.5"

      expect(response).to have_http_status(:ok)
      expect(calls).to all(satisfy { |points| points.values.all?(Integer) })
    end

    it "lets an enabled « Ajouter » add exactly one point: from 5 to 6 points spread, then every « Ajouter » is disabled" do
      open_step3({ strength: 3, dexterity: 2 })
      activate(page_doc, point_control(page_doc, :wisdom, :add))
      doc = page_doc

      expect(response).to have_http_status(:ok)
      expect(shown_points(allocation_text(doc, :wisdom))).to eq(1)
      expect(total_shown_points(doc)).to eq(6)
      CharacterCreationScreenHelpers::CHARACTERISTIC_NAMES.each_key { |key| expect(point_control(doc, key, :add).key?("disabled")).to be(true) }
    end

    it "lets an enabled « Retirer » take back exactly one point" do
      open_step3({ strength: 3, dexterity: 2, wisdom: 1 })
      activate(page_doc, point_control(page_doc, :strength, :remove))
      doc = page_doc

      expect(shown_points(allocation_text(doc, :strength))).to eq(2)
      expect(shown_points(allocation_text(doc, :dexterity))).to eq(2)
      expect(total_shown_points(doc)).to eq(5)
      expect(page_text).to include("1 point restant à répartir")
    end
  end

  describe "criterion 3: race +2 Force and job +1 Force with 3 points in Force show Force 16, decomposed Base 10 · Race +2 · Métier +1 · Points +3, the preview showing the same server value" do
    it "shows Force 16 with its decomposition at step 3" do
      open_step3({ strength: 3 })
      text = allocation_text(page_doc, :strength)

      expect(text).to include("Force")
      expect(text).to match(standalone_number(16))
      expect(text).to match(decomposition_pattern(race: 2, job: 1, points: 3))
    end

    it "shows the same Force 16 and decomposition in the panel « Aperçu de la fiche »" do
      open_step3({ strength: 3 })
      text = preview_characteristic(page_doc, :strength)&.text.to_s.squish

      expect(text).to match(standalone_number(16))
      expect(text).to match(decomposition_pattern(race: 2, job: 1, points: 3))
    end

    it "reaches Force 16 by pressing « Ajouter un point en Force » three times from no point" do
      open_step3
      expect(allocation_text(page_doc, :strength)).to match(standalone_number(13))

      3.times { activate(page_doc, point_control(page_doc, :strength, :add)) }

      expect(allocation_text(page_doc, :strength)).to match(standalone_number(16))
      expect(allocation_text(page_doc, :strength)).to match(decomposition_pattern(race: 2, job: 1, points: 3))
      expect(preview_characteristic(page_doc, :strength)&.text.to_s.squish).to match(standalone_number(16))
    end

    it "computes the values through Rules::CharacterSheet with the spread points, both displays showing its result" do
      allow(Rules::CharacterSheet).to receive(:call).and_wrap_original do |original, **arguments|
        sheet = original.call(**arguments)
        sheet.with(characteristics: sheet.characteristics.merge(strength: sheet.characteristics[:strength].merge(total: 42)))
      end

      open_step3({ strength: 3 })
      doc = page_doc

      expect(Rules::CharacterSheet).to have_received(:call).with(hash_including(points: hash_including(strength: 3))).at_least(:once)
      expect(allocation_text(doc, :strength)).to match(standalone_number(42))
      expect(allocation_text(doc, :strength)).not_to match(standalone_number(16))
      expect(preview_characteristic(doc, :strength)&.text.to_s.squish).to match(standalone_number(42))
    end

    it "ignores totals forged in the query" do
      open_step3({ strength: 3 }, strength: 99, total: 99, characteristics: { strength: { total: 99 } })

      expect(allocation_text(page_doc, :strength)).to match(standalone_number(16))
      expect(page_text).not_to match(standalone_number(99))
    end

    it "exposes no field other than step, race_id, job_id and points[<characteristic>] to send at step 3" do
      open_step3({ strength: 3 })

      names = screen_field_names(page_doc, party)
      expect(names).to include("points[strength]")
      expect(names.grep_v(CharacterCreationScreenHelpers::ALLOWED_FIELDS)).to be_empty
    end
  end

  describe "criterion 4: back to step 2, another job chosen, then step 3 again: the points are kept and every value includes the new job" do
    let(:spread) { { strength: 3, dexterity: 2, wisdom: 1 } }

    it "leads from step 2 to step 3 through « Continuer » once a race and a job are chosen" do
      open_screen(party, step: 2, race_id: orc.id, job_id: smith.id)
      activate(page_doc, control_named(page_doc, "Continuer"))

      expect(response).to have_http_status(:ok)
      expect(current_step_name(page_doc)).to include("Caractéristiques")
    end

    it "keeps the points and applies the modifiers of the new job after « Retour », a job change and « Continuer »" do
      open_step3(spread)
      activate(page_doc, control_named(page_doc, "Retour"))
      expect(current_step_name(page_doc)).to include("Métier")

      activate(page_doc, choice_for(page_doc, archer))
      expect(selected?(choice_for(page_doc, archer))).to be(true)

      activate(page_doc, control_named(page_doc, "Continuer"))
      doc = page_doc

      expect(current_step_name(doc)).to include("Caractéristiques")
      expect(allocation_text(doc, :strength)).to match(standalone_number(14))
      expect(allocation_text(doc, :strength)).to match(decomposition_pattern(race: 2, job: -1, points: 3))
      expect(allocation_text(doc, :dexterity)).to match(standalone_number(14))
      expect(allocation_text(doc, :dexterity)).to match(decomposition_pattern(race: 0, job: 2, points: 2))
      expect(allocation_text(doc, :wisdom)).to match(decomposition_pattern(race: 0, job: 0, points: 1))
      expect(total_shown_points(doc)).to eq(6)
      expect(preview_characteristic(doc, :strength)&.text.to_s.squish).to match(standalone_number(14))
    end

    it "keeps the points after « Retour » then « Continuer » without any change" do
      open_step3(spread)
      activate(page_doc, control_named(page_doc, "Retour"))
      activate(page_doc, control_named(page_doc, "Continuer"))
      doc = page_doc

      expect(allocation_text(doc, :strength)).to match(decomposition_pattern(race: 2, job: 1, points: 3))
      expect(total_shown_points(doc)).to eq(6)
    end
  end

  describe "access to step 3: same 404 as an unknown party for every account outside the players of the table", :own_account do
    let(:stranger) { create_account(3) }
    let(:other_table_player) { create_account(4).tap { |account| join(other_party, account, player_role) } }

    {
      "the game master of the table" => :game_master,
      "a stranger who belongs to no table" => :stranger,
      "a player of another table" => :other_table_player
    }.each do |label, account|
      it "answers 404 to #{label} at step 3, with the page of an unknown party, revealing no race nor job" do
        sign_in_as(public_send(account))
        get "/parties/#{Party.maximum(:id).to_i + 1_000}/characters/new"
        expected_body = response.body

        open_step3({ strength: 3 })

        expect(response).to have_http_status(:not_found)
        expect(response.body).to eq(expected_body)
        expect(response.body).not_to include(orc.name, smith.name, orc.own_skill)
      end
    end

    it "sends a visitor to the sign-in page at step 3" do
      open_step3({ strength: 3 })

      expect(response).to redirect_to("/users/sign_in")
    end
  end
end
