require "rails_helper"

# Acceptance specs for Trello DTjk102F (screen of the creation of a sheet,
# step 4 « Compétence bonus »), criteria 1, 2 and the summary of criterion 5,
# plus the access of step 4. The case "race and job carry the same skill" is
# [À VALIDER]: not tested.
# Contract: spec/support/character_creation_step_four_helpers.rb.
RSpec.describe "Character creation screen: bonus skill step", type: :request do
  include_context "étape compétence bonus"

  before { |example| sign_in_as(player) unless example.metadata[:own_account] }

  # Acts on a pool choice as a browser without JavaScript would: a button
  # submits its GET form, a radio is checked then its GET form is submitted.
  def choose(doc, control)
    return submit_with(doc, control) if control.name == "button"

    form = control.ancestors("form").first
    control["checked"] = "checked"
    get("#{URI(form['action']).path}?#{URI.encode_www_form(form_entries(doc, form, nil))}")
  end

  describe "reaching step 4" do
    it "leads from step 3 to step 4 through « Continuer » once the six points are spread" do
      open_screen(party, step: 3, race_id: seer.id, job_id: ranger.id, points: CharacterCreationStepFourHelpers::FULL_POINTS)
      activate(page_doc, control_named(page_doc, "Continuer"))

      expect(response).to have_http_status(:ok)
      expect(current_step_name(page_doc)).to include("Compétence bonus")
      expect(page_text).to include("Étape 4 sur 4")
    end

    it "offers every skill of the global pool, and only them, as a bonus skill choice" do
      open_step4

      expect(offered_bonus_ids(page_doc)).to eq(Skill.order(:id).pluck(:id))
    end
  end

  describe "criterion 1: at step 4 without a bonus skill chosen, « Créer ma fiche » is absent (or disabled with its reason written) and nothing posts to the creation" do
    it "renders no enabled submitter posting to the creation of the sheet" do
      open_step4

      expect(response).to have_http_status(:ok)
      expect(current_step_name(page_doc)).to include("Compétence bonus")
      expect(enabled_create_submitter(page_doc, party)).to be_nil
    end

    it "shows « Créer ma fiche » nowhere, or disabled with a reason written in its footer and readable by a screen reader" do
      open_step4
      doc = page_doc
      control = create_control(doc)
      next if control.nil?

      expect(disabled_control?(control)).to be(true), "« Créer ma fiche » is enabled without a bonus skill"
      footer = control.ancestors("footer").first || control.parent.parent
      reason = footer.text.squish.sub(CharacterCreationStepFourHelpers::CREATE_LABEL, "").strip
      expect(reason).not_to be_empty, "no reason written next to the disabled « Créer ma fiche »"
      expect(readable_by_screen_reader?(control)).to be(true)
    end

    it "keeps « Créer ma fiche » away when an unknown bonus skill id is forged in the query" do
      open_step4(bonus: Skill.new(id: Skill.maximum(:id).to_i + 1_000))

      expect(enabled_create_submitter(page_doc, party)).to be_nil
    end
  end

  describe "criterion 2: a pool skill named like the racial or the job skill, whatever its case, its leading or trailing spaces or its accents, is disabled with its reason, never selected, and the others stay choosable" do
    {
      "the exact name « Perception »" => [ "Perception", :racial ],
      "another case « perception »" => [ "perception", :racial ],
      "leading and trailing spaces « Perception  »" => [ "  Perception  ", :racial ],
      "an accent « Pérception »" => [ "Pérception", :racial ],
      "the job skill in capitals with a trailing space « SURVIE »" => [ "SURVIE ", :job ]
    }.each do |label, (name, origin)|
      context "with #{label} in the pool" do
        let!(:acquired) { create(:skill, name: name) }
        let(:reason) { origin == :racial ? CharacterCreationStepFourHelpers::RACIAL_REASON : CharacterCreationStepFourHelpers::JOB_REASON }

        it "disables the choice: no click nor key can activate it" do
          open_step4
          control = bonus_choice(page_doc, acquired)

          expect(control.key?("disabled")).to be(true), "#{name.inspect} is not disabled"
        end

        it "writes the reason « #{origin == :racial ? CharacterCreationStepFourHelpers::RACIAL_REASON : CharacterCreationStepFourHelpers::JOB_REASON} », readable by a screen reader" do
          open_step4
          doc = page_doc

          expect(spoken_text(doc, bonus_choice(doc, acquired))).to include(reason)
        end

        it "selects nothing and offers no « Créer ma fiche » when its id is forged in the query" do
          open_step4(bonus: acquired)
          doc = page_doc

          expect(selected?(bonus_choice(doc, acquired))).to be(false)
          expect(enabled_create_submitter(doc, party)).to be_nil
          expect(summary_text(doc)).not_to match(/Bonus\s*#{Regexp.escape(name.strip)}/)
        end

        it "leaves the other skills of the pool choosable, without a reason" do
          open_step4
          doc = page_doc

          [ insight, stealth ].each do |skill|
            control = bonus_choice(doc, skill)
            expect(control.key?("disabled")).to be(false), "#{skill.name} is disabled"
            expect(spoken_text(doc, control)).not_to include("déjà acquise")
          end
        end
      end
    end

    it "keeps « Perspicacité » choosable: a close but different name is not the racial « Perception »" do
      create(:skill, name: "Perception")
      open_step4

      expect(bonus_choice(page_doc, insight).key?("disabled")).to be(false)
    end

    it "compares the own skill without its accents either: a racial « Pérception » disables « Perception » of the pool" do
      seer.update!(own_skill: "Pérception")
      acquired = create(:skill, name: "Perception")
      open_step4
      doc = page_doc

      expect(bonus_choice(doc, acquired).key?("disabled")).to be(true)
      expect(spoken_text(doc, bonus_choice(doc, acquired))).to include(CharacterCreationStepFourHelpers::RACIAL_REASON)
    end

    it "offers « Créer ma fiche » once a choosable skill is chosen, even with a disabled one in the pool" do
      create(:skill, name: "perception")
      open_step4
      choose(page_doc, bonus_choice(page_doc, stealth))

      expect(response).to have_http_status(:ok)
      expect(selected?(bonus_choice(page_doc, stealth))).to be(true)
      expect(enabled_create_submitter(page_doc, party)).not_to be_nil
    end
  end

  describe "criterion 5 (summary): with the four steps filled, the summary shows three distinct skills with their origin Raciale · Métier · Bonus" do
    before { open_step4(bonus: stealth) }

    let(:doc) { page_doc }

    it "selects the chosen bonus skill" do
      expect(selected?(bonus_choice(doc, stealth))).to be(true)
      expect(selected?(bonus_choice(doc, insight))).to be(false)
    end

    it "lists in the summary the racial, the job and the bonus skill with their origin, in that order" do
      expect(summary_panel(doc)).not_to be_nil, "no <aside> named « Aperçu de la fiche » or « Récapitulatif final »"
      expect(summary_text(doc)).to match(/Raciale.*Perception.*Métier.*Survie.*Bonus.*Discrétion/m)
    end

    it "shows the race, the job and the characteristics computed by the server in the summary" do
      expect(summary_text(doc)).to include("Veilleur", "Coureur des bois")
      expect(summary_panel(doc).at_css("[data-characteristic='wisdom']")&.text.to_s.squish).to match(standalone_number(12))
    end

    it "renders a creation form carrying the race, the job, the bonus skill and the six points" do
      submitter = enabled_create_submitter(doc, party)
      expect(submitter).not_to be_nil, "no enabled « Créer ma fiche » submitter"
      expect(accessible_name(doc, submitter)).to eq(CharacterCreationStepFourHelpers::CREATE_LABEL)

      form = submitter["form"] ? doc.at_css("form##{submitter['form']}") : submitter.ancestors("form").first
      fields = form_entries(doc, form, submitter).to_h
      expect(fields).to include("race_id" => seer.id.to_s, "job_id" => ranger.id.to_s, "bonus_skill_id" => stealth.id.to_s,
                                "points[strength]" => "2", "points[dexterity]" => "2", "points[constitution]" => "2")
      expect(fields.keys).to include("points[intelligence]", "points[wisdom]", "points[charisma]")
      expect(fields.except("points[intelligence]", "points[wisdom]", "points[charisma]").keys)
        .to all(match(CharacterCreationScreenHelpers::ALLOWED_FIELDS))
    end
  end

  describe "access to step 4: same 404 as an unknown party for anyone outside the table" do
    let(:stranger) { create_account(3) }
    let(:other_table_player) { create_account(4).tap { |account| join(other_party, account, player_role) } }

    def unknown_party_body
      get "/parties/#{Party.maximum(:id).to_i + 1_000}/characters/new?step=4"
      expect(response).to have_http_status(:not_found)
      response.body
    end

    { "the game master of the table" => :game_master, "a stranger" => :stranger,
      "a player of another table" => :other_table_player }.each do |label, account|
      it "answers #{label} with the 404 of an unknown party", :own_account do
        sign_in_as(public_send(account))
        expected = unknown_party_body
        open_step4(bonus: stealth)

        expect(response).to have_http_status(:not_found)
        expect(response.body).to eq(expected)
      end
    end

    it "sends a visitor to the sign-in page", :own_account do
      open_step4(bonus: stealth)

      expect(response).to redirect_to("/users/sign_in")
    end
  end
end
