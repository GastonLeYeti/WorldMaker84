require "rails_helper"

# Screen of the creation of a party, step « Calibrage » (name, pitch, size in
# NPCs, draw per section, summary) and its validation towards the game
# master's Partie tab.
RSpec.describe "Party creation screen: calibration step", type: :request do
  include_context "création de partie, étape Univers"
  include PartyGenerationJobHelpers

  around { |example| with_test_queue_adapter { with_forgery_protection { example.run } } }

  before { sign_in_with_token(gm_a) }

  # Signs in through the form with its CSRF token (forgery protection is on).
  def sign_in_with_token(user)
    get "/users/sign_in"
    token = response.body[/name="authenticity_token" value="([^"]+)"/, 1]
    post "/users/sign_in", params: { authenticity_token: token, user: { email: user.email, password: valid_password } }
  end

  def open_calibration(universe = far_west)
    open_creation(step: 3, universe_id: universe.is_a?(Universe) ? universe.id : universe)
  end

  def calibration_form(doc = page_doc) = doc.at_css("form#party-calibration-form")

  # Submits the calibration form as a browser would, with +overrides+ on its fields.
  def submit_calibration(overrides = {})
    form = calibration_form
    fields = form_params(form, form)
    fields.merge!(overrides.transform_keys { |key| "party[#{key}]" })
    token = page_doc.at_css("meta[name='csrf-token']")["content"]
    post form["action"], params: fields, headers: { "X-CSRF-Token" => token }
  end

  def error_near(field_id) = page_doc.at_css("##{field_id}-error")&.text&.squish

  def recap_value(label)
    recap = page_doc.at_css(".party-creation__recap")
    term = recap.css("dt").find { |dt| dt.text.squish == label }
    term&.next_element&.text&.squish
  end

  describe "criterion 1: an empty name" do
    it "writes the refusal next to the name field and creates no party" do
      open_calibration

      expect { submit_calibration(name: "") }.not_to change(Party, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_near("party-name")).to be_present
      expect(page_doc.at_css("#party-name")["aria-describedby"]).to include("party-name-error")
    end
  end

  describe "criterion 2: two quick submissions of the same form" do
    it "creates a single party and lands both on its Partie tab" do
      open_calibration
      form_doc = page_doc

      expect do
        2.times do
          post calibration_form(form_doc)["action"],
               params: form_params(calibration_form(form_doc), calibration_form(form_doc)).merge("party[name]" => "Les Brumes d'Ys"),
               headers: { "X-CSRF-Token" => form_doc.at_css("meta[name='csrf-token']")["content"] }
          expect(response).to redirect_to("/parties/#{Party.order(:id).last.id}/partie-mj")
        end
      end.to change(Party, :count).by(1)
      jobs = ActiveJob::Base.queue_adapter.enqueued_jobs.select { |job| job[:job] == PartyGenerationJob }
      expect(jobs.size).to eq(1)
    end

    it "limits the key to the account: another account sending the same key creates its own party" do
      key = SecureRandom.uuid
      submit = lambda do
        open_calibration
        form = calibration_form
        post form["action"], params: form_params(form, form).merge("party[name]" => "Les Brumes d'Ys", "party[creation_key]" => key),
                             headers: { "X-CSRF-Token" => page_doc.at_css("meta[name='csrf-token']")["content"] }
        Party.order(:id).last
      end
      first = submit.call
      other = create(:user)
      reset!
      sign_in_with_token(other)
      second = nil

      expect { second = submit.call }.to change(Party, :count).by(1)
      expect(response).to redirect_to("/parties/#{second.id}/partie-mj")
      expect(second.id).not_to eq(first.id)
      expect(second.party_memberships.pluck(:user_id, :role)).to eq([ [ other.id, "gm" ] ])
      expect(second.creation_key).not_to eq(first.creation_key)
    end

    it "gives every display of the step a new form key" do
      open_calibration
      first = calibration_form.at_css("input[name='party[creation_key]']")["value"]
      open_calibration

      expect(calibration_form.at_css("input[name='party[creation_key]']")["value"]).not_to eq(first)
    end
  end

  describe "criterion 3: the pitch is kept as typed" do
    it "accepts an empty pitch" do
      open_calibration
      submit_calibration(name: "Table A", pitch: "")

      expect(response).to have_http_status(:see_other)
      expect(Party.order(:id).last.pitch.to_s).to eq("")
    end

    it "keeps a pitch of several paragraphs as typed" do
      pitch = "Sous Ombrelieu, les galeries se rouvrent.\n\nLes personnages sont des sapeurs.\n\nTout le monde croit la porte murée."
      open_calibration
      submit_calibration(name: "Table B", pitch: pitch)

      expect(Party.order(:id).last.pitch).to eq(pitch)
    end
  end

  describe "criterion 4: a successful validation" do
    it "opens the game master's Partie tab of the new table, which says « en génération », never the map" do
      open_calibration
      submit_calibration(name: "Les Brumes d'Ys")

      party = Party.order(:id).last
      expect(response).to redirect_to("/parties/#{party.id}/partie-mj")
      expect(response.location).not_to include("carte")
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(page_text).to include(I18n.t("activerecord.attributes.party.statuses.generating"))
    end
  end

  describe "criterion 5: the size is announced in NPCs in the summary" do
    it "offers the three sizes as 10, 30 and 50 NPCs, never « éléments »" do
      open_calibration

      segments = page_doc.css(".party-creation__size .ds-segmented__segment").map { |node| node.text.squish }
      expect(segments).to eq([ "Petite · 10 PNJ", "Moyenne · 30 PNJ", "Grande · 50 PNJ" ])
      expect(page_text).not_to match(/éléments générés|éléments par référentiel/)
    end

    { "small" => "10 PNJ", "medium" => "30 PNJ", "large" => "50 PNJ" }.each do |size, npcs|
      it "repeats the size « #{size} » as #{npcs}, with the universe, the draws and the name typed" do
        open_calibration
        submit_calibration(name: "", size: size, weapons_count: "12")

        expect(recap_value("Taille")).to eq(npcs)
        expect(recap_value("Nom")).to eq("À saisir")
        expect(recap_value("Armes tirées")).to eq("12")
        expect(recap_value("Créatures tirées")).to eq("50")
        expect(page_doc.at_css(".party-creation__recap-name").text.squish).to eq("Far-West")
      end
    end
  end

  describe "criterion 6: the number drawn per section" do
    it "prefills both draws at 50" do
      open_calibration

      expect(page_doc.at_css("#party-weapons-count")["value"]).to eq("50")
      expect(page_doc.at_css("#party-creatures-count")["value"]).to eq("50")
      expect([ recap_value("Armes tirées"), recap_value("Créatures tirées") ]).to eq(%w[50 50])
    end

    it "refuses -3 weapons with a written error next to the field, and creates nothing" do
      open_calibration

      expect { submit_calibration(name: "Table", weapons_count: "-3") }.not_to change(Party, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(error_near("party-weapons-count")).to be_present
      expect(page_doc.at_css("#party-weapons-count")["value"]).to eq("-3")
    end

    it "creates the party with 10 weapons and all the creatures, repeated as is in the summary of a refused form" do
      open_calibration
      submit_calibration(name: "", weapons_count: "10", creatures_all: "1")

      expect(recap_value("Armes tirées")).to eq("10")
      expect(recap_value("Créatures tirées")).to eq("Tout")
      expect(page_doc.at_css("#party-creatures-all").key?("checked")).to be(true)

      submit_calibration(name: "Table", weapons_count: "10", creatures_all: "1")
      party = Party.order(:id).last
      expect([ party.weapons_draw, party.creatures_draw ]).to eq([ 10, :all ])
    end

    it "offers no draw for a blank universe and says that nothing will be drawn" do
      open_calibration(PartiesController::BLANK)

      expect(page_doc.at_css("#party-weapons-count")).to be_nil
      expect(page_doc.at_css("#party-creatures-count")).to be_nil
      expect(page_text).to include(I18n.t("parties.new.calibration.draws.blank"))
    end
  end

  describe "criterion 7: accessibility of the step" do
    it "labels every field and keeps the submit button inside the form" do
      open_calibration

      %w[party-name party-pitch party-weapons-count party-creatures-count party-weapons-all party-creatures-all].each do |id|
        expect(page_doc.at_css("label[for='#{id}']")).to be_present, "no label for ##{id}"
      end
      expect(calibration_form.key?("novalidate")).to be(true), "the server writes the refusals, not the browser bubbles"
      submit = page_doc.at_css("button[type='submit'][form='party-calibration-form']")
      expect(submit.text.squish).to eq(I18n.t("parties.new.calibration.submit"))
      expect(page_doc.css(".party-creation__size .ds-segmented__segment").map { |node| node["type"] }.uniq).to eq([ "button" ])
    end
  end

  describe "malformed query" do
    it "never answers with a server error to a party parameter that is not a form" do
      [ { party: "x" }, { party: [ "x" ] }, { invitee_ids: "x" }, { invitee_ids: { a: "b" } } ].each do |query|
        open_creation(step: 3, universe_id: "blank", **query)

        expect(response).to have_http_status(:ok), "#{query} answered #{response.status}"
      end
    end
  end

  it "refuses a draw above the bound next to its field" do
    open_calibration

    expect { submit_calibration(weapons_count: "99999999999") }.not_to change(Party, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(error_near("party-weapons-count")).to include("1000")
  end
end
