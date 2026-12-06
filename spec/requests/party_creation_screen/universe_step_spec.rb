require "rails_helper"

# Acceptance specs for Trello YmJ1nwXD (screen of the creation of a party,
# step 1 « Univers » and three-step stepper), criteria 1 to 4.
# Contract: spec/support/party_creation_screen_helpers.rb.
RSpec.describe "Party creation screen: universe step", type: :request do
  include_context "création de partie, étape Univers"

  describe "access" do
    it "sends a visitor to the sign-in page" do
      get creation_path

      expect(response).to redirect_to(new_user_session_path)
    end

    it "is served to any signed-in account" do
      sign_in_as(gm_b)
      open_creation

      expect(response).to have_http_status(:ok)
      expect(current_step_name(page_doc)).to include("Univers")
    end
  end

  describe "criterion 1: A sees neither the name nor the content of a universe of B, only own and official universes" do
    before { sign_in_as(gm_a) }

    it "offers exactly the universes of A, the official universes and the blank universe" do
      open_creation

      expect(response).to have_http_status(:ok)
      expected = [ valmorne, ombrelieu, far_west, cyberpunk ].map { |u| u.id.to_s } + [ "blank" ]
      expect(offered_universe_values(page_doc)).to eq(expected.sort)
    end

    it "never contains the name nor the content of the universe of B" do
      open_creation

      [ secret_of_b.name, "Race secrète de Bertille", "Métier secret de Bertille", "Arme secrète de Bertille" ].each do |text|
        expect(response.body).not_to include(text)
      end
    end

    it "shows nothing of B's universe when its id is forged in the query, at step 1 or step 2" do
      [ { universe_id: secret_of_b.id }, { step: 2, universe_id: secret_of_b.id } ].each do |query|
        get creation_path(**query)
        follow_redirect! while response.redirect?

        expect(response.body).not_to include(secret_of_b.name)
        expect(response.body).not_to include("Race secrète de Bertille")
        expect(page_doc.css("[aria-pressed='true'][name='universe_id'], input[name='universe_id'][checked]")).to be_empty
        expect(current_step_name(page_doc).to_s).not_to include("Joueurs") if response.ok?
      end
    end
  end

  describe "criterion 2: an own universe announces its races, jobs and weapons, an official one its 6 races" do
    before do
      sign_in_as(gm_a)
      open_creation
    end

    it "announces on the universe of the game master its number of races, jobs and weapons" do
      body = choice_body(page_doc, universe_choice(page_doc, valmorne)).text.squish

      expect(body).to include("Valmorne")
      expect(body).to match(/(?<!\d)3 races\b/)
      expect(body).to match(/(?<!\d)2 métiers\b/)
      expect(body).to match(/(?<!\d)4 armes\b/)
    end

    it "counts only the content of that universe, in the singular for one" do
      body = choice_body(page_doc, universe_choice(page_doc, ombrelieu)).text.squish

      expect(body).to match(/(?<!\d)1 race\b(?!s)/)
      expect(body).to match(/(?<!\d)1 métier\b(?!s)/)
      expect(body).to match(/(?<!\d)1 arme\b(?!s)/)
    end

    it "announces the 6 races of an official universe" do
      doc = page_doc
      choice = universe_choice(doc, far_west)
      section = choice.ancestors("section, fieldset").first || choice.parent

      expect(choice_body(doc, choice).text.squish).to include("Far-West")
      expect(section.text.squish).to match(/(?<!\d)6 races\b/)
    end
  end

  describe "criterion 3: an official choice is kept after going to the next step and back, the copy is announced, nothing is written" do
    before { sign_in_as(gm_a) }

    def go_forward_and_back(value)
      open_creation(universe_id: value.is_a?(Universe) ? value.id : value)
      continue = control_named(page_doc, "Continuer")
      expect(continue).not_to be_nil, "no « Continuer » control at step 1"
      activate(page_doc, continue)

      expect(response).to have_http_status(:ok)
      expect(current_step_name(page_doc)).to include("Joueurs")

      back = control_named(page_doc, "Retour") ||
             creation_stepper(page_doc)&.css("a[href]")&.find { |link| link.text.include?("Univers") }
      expect(back).not_to be_nil, "no « Retour » control at step 2"
      activate(page_doc, back)

      expect(response).to have_http_status(:ok)
      expect(current_step_name(page_doc)).to include("Univers")
    end

    it "keeps the official universe selected after Continuer then Retour" do
      go_forward_and_back(far_west)

      expect(selected?(universe_choice(page_doc, far_west))).to be(true)
      expect(selected?(universe_choice(page_doc, valmorne))).to be(false)
    end

    it "shows, for the chosen official universe, that its referential will be copied into a universe of the table" do
      go_forward_and_back(far_west)

      expect(page_text).to match(PartyCreationScreenHelpers::COPY_SENTENCE)
      expect(page_text).to include("Far-West")
    end

    it "keeps an own universe and the blank universe selected the same way" do
      go_forward_and_back(valmorne)
      expect(selected?(universe_choice(page_doc, valmorne))).to be(true)

      go_forward_and_back("blank")
      expect(selected?(universe_choice(page_doc, "blank"))).to be(true)
    end

    it "creates and copies nothing in the database while going through the steps" do
      expect { go_forward_and_back(far_west) }.not_to(change { referential_snapshot })
      expect(Universe.where(name: "Far-West").count).to eq(1)
    end
  end

  describe "criterion 4: without a chosen universe, the game master cannot go on and a written reason says why" do
    before { sign_in_as(gm_a) }

    it "disables « Continuer » and ties it to a visible written reason" do
      open_creation
      doc = page_doc
      continue = control_named(doc, "Continuer")

      expect(continue).not_to be_nil
      expect(disabled_control?(continue)).to be(true)
      expect(continue["href"]).to be_blank
      expect(described_by_text(doc, continue)).to be_present
    end

    it "keeps a forged request for the next steps at step 1, with the same reason" do
      open_creation
      continue = control_named(page_doc, "Continuer")
      expect(continue).not_to be_nil, "no « Continuer » control at step 1"
      reason = described_by_text(page_doc, continue)
      expect(reason).to be_present

      [ { step: 2 }, { step: 3 }, { step: 2, universe_id: 0 } ].each do |query|
        get creation_path(**query)
        follow_redirect! while response.redirect?

        expect(response).to have_http_status(:ok)
        expect(current_step_name(page_doc)).to include("Univers")
        expect(page_text).to include(reason)
      end
    end

    it "enables « Continuer » once a universe is chosen" do
      open_creation(universe_id: valmorne.id)
      continue = control_named(page_doc, "Continuer")

      expect(continue).not_to be_nil, "no « Continuer » control at step 1"
      expect(disabled_control?(continue)).to be(false)
    end
  end
end
