require "rails_helper"

# Acceptance specs for Trello DTjk102F (screen of the creation of a sheet,
# « Créer ma fiche »), criteria 3, 4 and 5 (saving and arrival on « Ma
# fiche »), plus the access of the HTML submission. The JSON contract of
# Hms0KlC7 (spec/requests/character_creation/) stays unchanged.
# Contract: spec/support/character_creation_step_four_helpers.rb.
RSpec.describe "Character creation screen: sheet submission", type: :request do
  include_context "étape compétence bonus"

  before { |example| sign_in_as(player) unless example.metadata[:own_account] }

  # The step 4 screen with « Discrétion » chosen, ready to be submitted.
  def ready_screen
    open_step4(bonus: stealth)
    expect(response).to have_http_status(:ok)
    page_doc
  end

  def player_sheets = Character.where(party_id: party.id, user_id: player.id)

  describe "criterion 3: a double click on « Créer ma fiche » creates a single sheet" do
    it "creates one sheet only when the same form is submitted twice (request)" do
      doc = ready_screen

      expect do
        submit_creation(doc, party)
        submit_creation(doc, party)
      end.to change(player_sheets, :count).by(1)
      expect(response.status).to be < 500
    end

    it "lets Turbo drive the creation form, which disables its submitter while the request runs (component)" do
      doc = ready_screen
      submitter = enabled_create_submitter(doc, party)
      expect(submitter).not_to be_nil, "no enabled « Créer ma fiche » submitter"

      form = submitter["form"] ? doc.at_css("form##{submitter['form']}") : submitter.ancestors("form").first
      turbo_off = ([ submitter, form ] + form.ancestors.to_a).any? { |node| node.is_a?(Nokogiri::XML::Element) && node["data-turbo"] == "false" }
      expect(turbo_off).to be(false), "the creation form opts out of Turbo"
      expect(read_repository_file("app/javascript/application.js")).to match(%r{@hotwired/turbo(-rails)?})
    end
  end

  describe "criterion 4: an error answer of the server is written in clear near the step, the choices are kept and no sheet is shown as created" do
    it "answers a forged spread of 5 points with 422, the message of the rule and no sheet" do
      expect do
        post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth, points: { strength: 3, dexterity: 2 }))
      end.not_to change(Character, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.media_type).to eq("text/html")
      main = page_doc.at_css("main")
      expect(main&.text.to_s.squish).to include("Les points répartis doivent totaliser exactement 6.")
    end

    it "keeps the race, the job, the points and the bonus skill chosen on the re-rendered screen" do
      post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth, points: { strength: 3, dexterity: 2 }))
      doc = page_doc

      expect(summary_text(doc)).to include("Veilleur", "Coureur des bois", "Discrétion")
      expect(summary_panel(doc).at_css("[data-characteristic='strength']")&.text.to_s.squish).to match(decomposition_pattern(race: 0, job: 0, points: 3))
    end

    it "answers a forged bonus skill already acquired (« perception » for « Perception ») with 422 and its reason in clear" do
      acquired = create(:skill, name: "perception")

      expect do
        post_creation_html(party, creation_params(race: seer, job: ranger, bonus: acquired))
      end.not_to change(Character, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page_doc.at_css("main")&.text.to_s.squish).to include("est déjà acquise par la race ou le métier.")
    end

    it "never redirects to « Ma fiche » nor announces a created sheet on a refusal" do
      post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth, points: { strength: 3, dexterity: 2 }))

      expect(response).not_to be_redirect
      expect(page_doc.css("main [role='alert'], main [aria-live]").map { |node| node.text.squish }.join(" ")).not_to match(/fiche (a été )?créée/i)
    end

    it "answers a second sheet of the same player with a plain refusal, not a server error" do
      submit_creation(ready_screen, party)
      post_creation_html(party, creation_params(race: seer, job: ranger, bonus: insight))

      expect(response).to have_http_status(:unprocessable_content)
      expect(player_sheets.count).to eq(1)
    end
  end

  describe "criterion 5: with the four steps filled, the sheet is saved with the choices and the player lands on the « Ma fiche » tab" do
    it "saves the sheet of the signed-in player for this party with the race, the job, the bonus skill and the points chosen" do
      expect { submit_creation(ready_screen, party) }.to change(player_sheets, :count).by(1)

      sheet = player_sheets.sole
      expect([ sheet.race_id, sheet.job_id, sheet.bonus_skill_id ]).to eq([ seer.id, ranger.id, stealth.id ])
      expect(Character::POINT_COLUMNS.map { |column| sheet[column] }).to eq([ 2, 2, 2, 0, 0, 0 ])
    end

    it "redirects to the « Ma fiche » tab of the party" do
      submit_creation(ready_screen, party)
      target = my_sheet_tab_path(party)

      expect(target).not_to be_nil, "the « Ma fiche » tab declares no page in TabRegistry"
      expect(response).to have_http_status(:see_other).or have_http_status(:found)
      expect(URI(response.location).path).to eq(target)
    end

    it "creates the sheet through the form of the page with CSRF protection enabled, as in production" do
      with_forgery_protection do
        doc = ready_screen
        expect(doc.at_css("input[name='authenticity_token']")).not_to be_nil, "the creation form carries no CSRF token"
        expect { submit_creation(doc, party) }.to change(player_sheets, :count).by(1)
      end
    end

    it "refuses a submission whose CSRF token is forged" do
      with_forgery_protection do
        expect do
          post creation_path(party), params: creation_params(race: seer, job: ranger, bonus: stealth).merge(authenticity_token: "forged"),
                                     headers: CharacterCreationStepFourHelpers::HTML_HEADERS
        end.not_to change(Character, :count)
      end
    end
  end

  describe "access of the HTML submission: nothing is written outside the players of the table" do
    let(:stranger) { create_account(3) }
    let(:other_table_player) { create_account(4).tap { |account| join(other_party, account, player_role) } }

    { "the game master of the table" => :game_master, "a stranger" => :stranger,
      "a player of another table" => :other_table_player }.each do |label, account|
      it "refuses #{label} (403 or 404) and creates no sheet", :own_account do
        sign_in_as(public_send(account))

        expect { post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth)) }.not_to change(Character, :count)
        expect(response).to have_http_status(:not_found).or have_http_status(:forbidden)
      end
    end

    it "answers a stranger exactly like an unknown party", :own_account do
      sign_in_as(stranger)
      post_creation_html(Party.new(id: Party.maximum(:id).to_i + 1_000), creation_params(race: seer, job: ranger, bonus: stealth))
      expected = [ response.status, response.body ]
      post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth))

      expect([ response.status, response.body ]).to eq(expected)
    end

    it "sends a visitor to the sign-in page and creates no sheet", :own_account do
      expect { post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth)) }.not_to change(Character, :count)
      expect(response).to redirect_to("/users/sign_in")
    end

    it "attaches the sheet to the signed-in account, never to a user id of the request" do
      post_creation_html(party, creation_params(race: seer, job: ranger, bonus: stealth).merge(user_id: game_master.id))

      expect(Character.where(user_id: game_master.id)).to be_empty
    end
  end
end
