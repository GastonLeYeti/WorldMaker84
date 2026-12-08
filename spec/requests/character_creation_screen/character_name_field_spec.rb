require "rails_helper"

# Acceptance (Trello GRKN6QQO "Nom de personnage"), creation screen side of
# criteria 1 and 4. The step that shows the name field is chosen by the
# developer (the planches say nothing of it): these specs accept any of the
# four steps. Contract: spec/support/character_creation_step_four_helpers.rb
# (field `name`, DEFAULT_NAME typed by the player) and
# spec/factories/characters.rb.
RSpec.describe "Character creation screen: character name", type: :request do
  include_context "étape compétence bonus"

  before { sign_in_as(player) }

  def player_sheets = Character.where(party_id: party.id, user_id: player.id)

  # Query of each of the four steps, every earlier choice made.
  def step_queries
    full = step4_query(race: seer, job: ranger, bonus: stealth, name: nil)
    [ { step: 1 }, full.slice(:race_id).merge(step: 2), full.slice(:race_id, :job_id).merge(step: 3),
      full ]
  end

  # Visible text fields named `name` of the main area.
  def visible_name_fields(doc)
    doc.css("main input[name='name']").reject { |node| %w[hidden submit button radio checkbox].include?(node["type"]) }
  end

  def model_messages_for(name)
    Character.new(name: name).tap(&:validate).errors.full_messages_for(:name)
  end

  def main_text = page_doc.at_css("main")&.text.to_s.squish

  describe "the name is typed at one step of the creation" do
    it "offers, at one of the four steps, a visible text field « name » with an accessible name" do
      fields = step_queries.flat_map do |query|
        open_screen(party, **query)
        expect(response).to have_http_status(:ok)
        doc = page_doc
        visible_name_fields(doc).map { |field| accessible_name(doc, field) }
      end

      expect(fields).not_to be_empty, "no visible « name » text field at any step of the creation"
      expect(fields).to all(be_present)
    end

    it "makes the creation form post a « name » field" do
      open_step4(bonus: stealth)
      doc = page_doc
      submitter = enabled_create_submitter(doc, party)
      expect(submitter).not_to be_nil, "no enabled « Créer ma fiche » submitter"

      form = submitter["form"] ? doc.at_css("form##{submitter['form']}") : submitter.ancestors("form").first
      expect(form_entries(doc, form, submitter).map(&:first)).to include("name")
    end
  end

  describe "criterion 4: a valid name with edge spaces is saved without them" do
    it "saves the name typed in the creation form, stripped of its edge spaces, and lands on « Ma fiche »" do
      open_step4(bonus: stealth)

      expect { submit_creation(page_doc, party, typed_name: "   Ysolde la Grise  ") }.to change(player_sheets, :count).by(1)
      expect(player_sheets.sole.name).to eq("Ysolde la Grise")
      expect(URI(response.location).path).to eq(my_sheet_tab_path(party))
    end
  end

  describe "criterion 1: an empty, blank or too long name is refused in clear on the screen, nothing is created" do
    {
      "an empty name" => "",
      "spaces only" => "    ",
      "31 characters once the edge spaces are removed" => "  #{'h' * 31}  "
    }.each do |label, name|
      it "answers #{label} with 422, the message of the rule in the main area and no sheet" do
        expect { post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth, name: name)) }
          .not_to change(Character, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.media_type).to eq("text/html")
        messages = model_messages_for(name)
        expect(messages).not_to be_empty
        expect(messages.join(" ")).not_to match(/translation missing/i)
        expect(main_text).to include(*messages)
      end
    end

    it "refuses the name typed in the form when it is blank, without creating the sheet" do
      open_step4(bonus: stealth)

      expect { submit_creation(page_doc, party, typed_name: "   ") }.not_to change(Character, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "keeps the typed name in the « name » field of the screen re-rendered after another refusal" do
      post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth, name: "Ysolde",
                                                         points: { strength: 3, dexterity: 2 }))

      expect(response).to have_http_status(:unprocessable_content)
      expect(page_doc.css("main input[name='name']").map { |field| field["value"] }).to include("Ysolde")
    end
  end
end
