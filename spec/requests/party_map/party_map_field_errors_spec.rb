require "rails_helper"

# Acceptance specs for Trello ZVuHzXsR « Aperçu et enregistrement de la carte :
# erreurs de validation par champ (field_errors) en plus de la liste à plat ».
#
# Contract (ticket):
# - `POST /parties/:party_id/map_preview` and `POST /parties/:party_id/map`:
#   a 422 keeps `errors` (flat list of French messages, unchanged) and adds
#   `field_errors`: an object whose keys are the names of the faulty parameters
#   (allowlist: width, height, ambiance, cities, density, seed) and whose values
#   are lists of French messages (config/locales/fr.yml).
# - an error that targets no field (a map already saved) is only in `errors`.
# - success answers are unchanged, without `errors` nor `field_errors`.
RSpec.describe "Map of a party: validation errors by field (field_errors)", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  def field_keys = %w[width height ambiance cities density seed]

  let(:json_headers) { { "ACCEPT" => "application/json" } }
  let(:settings) { { width: 20, height: 15, ambiance: "forest", cities: 2, density: 30, seed: 4242 } }

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:stranger) { create_account(3) }
  let!(:other_table_game_master) { create_account(4).tap { |account| join(other_party, account, gm_role) } }

  def preview(params, target = party)
    post "/parties/#{target.id}/map_preview", params: params, headers: json_headers
  end

  def save_map(params, target = party)
    post "/parties/#{target.id}/map", params: params, headers: json_headers
  end

  def save_generated(**overrides)
    save_map(settings.merge(overrides).merge(mode: "generated"))
  end

  def save_empty(width:, height:)
    save_map({ mode: "empty", width: width, height: height })
  end

  def json_body
    expect(response.media_type).to eq("application/json"), "expected JSON, got #{response.status} #{response.media_type}"
    response.parsed_body
  end

  def snapshot = MapState.order(:id).pluck(:id, :party_id, :width, :height, :cells, :start_points, :updated_at)

  def message_for(key)
    interpolation = { "width" => { max: MapState::MAX_SIZE }, "height" => { max: MapState::MAX_SIZE },
                      "cities" => { max: MapGen::Generator::MAX_CITIES } }.fetch(key, {})
    I18n.t("parties.map.errors.#{key}", **interpolation)
  end

  def validation_messages = field_keys.map { |key| message_for(key) }

  # 422 with the flat list kept and the per-field object, French messages only,
  # every per-field message also present in the flat list.
  def expect_field_errors(expected_keys)
    expect(response).to have_http_status(:unprocessable_content)
    body = json_body
    expect(body["errors"]).to be_an(Array).and(be_present)
    expect(body["errors"]).to all(be_a(String).and(be_present))

    field_errors = body["field_errors"]
    expect(field_errors).to be_a(Hash)
    expect(field_errors.keys).to match_array(expected_keys)
    expected_keys.each do |key|
      expect(field_errors[key]).to be_an(Array).and(be_present)
      expect(field_errors[key]).to all(be_a(String))
      expect(field_errors[key]).to include(message_for(key))
      expect(body["errors"]).to include(*field_errors[key])
    end
    expect(response.body).not_to match(/translation missing|ArgumentError|ActiveRecord|SELECT /i)
  end

  def expect_no_field_errors(body)
    expect(body["field_errors"].presence).to be_nil
  end

  describe "criterion 1: Étant donné un joueur, un étranger ou un anonyme / Quand il envoie une demande d'aperçu ou " \
           "d'enregistrement invalide / Alors la réponse reste un 404 ou un refus sans `field_errors` ni message de " \
           "validation, et rien n'est écrit" do
    invalid = { width: 101, height: 0, cities: 3, density: 101, ambiance: "nowhere", seed: "abc" }

    def expect_refusal_without_validation_details
      expect(response.status).to eq(404).or(eq(401)).or(eq(302)).or(eq(403))
      expect(response.body).not_to include("field_errors")
      validation_messages.each { |message| expect(response.body).not_to include(message) }
    end

    { "joueur" => :player, "étranger" => :stranger, "MJ d'une autre table" => :other_table_game_master }.each do |label, who|
      it "refuses an invalid preview of a #{label} without field_errors nor validation message, and writes nothing" do
        sign_in_via_form(email: public_send(who).email)

        expect { preview(invalid) }.not_to change { snapshot }
        expect_refusal_without_validation_details
      end

      it "refuses an invalid generated save of a #{label} without field_errors nor validation message, and writes nothing" do
        sign_in_via_form(email: public_send(who).email)

        expect { save_map(invalid.merge(mode: "generated")) }.not_to change { snapshot }
        expect_refusal_without_validation_details
      end
    end

    it "refuses an invalid preview and save of an anonyme without field_errors nor validation message, and writes nothing" do
      expect { preview(invalid) }.not_to change { snapshot }
      expect_refusal_without_validation_details
      expect { save_map(invalid.merge(mode: "empty")) }.not_to change { snapshot }
      expect_refusal_without_validation_details
    end
  end

  describe "criterion 2: Étant donné le MJ d'une table sans carte / Quand il demande un aperçu avec une largeur de 101 / " \
           "Alors la réponse est un 422 dont `field_errors` contient la clé `width` avec un message en français, " \
           "`errors` contient toujours la liste à plat des messages, et aucune carte n'est écrite" do
    before { sign_in_via_form(email: game_master.email) }

    it "answers 422 with field_errors { width: [message] } and the flat errors list for a preview of width 101, writing nothing" do
      expect { preview(settings.merge(width: 101)) }.not_to change(MapState, :count)

      expect_field_errors(%w[width])
      expect(json_body["errors"]).to eq([ message_for("width") ])
    end

    it "answers 422 with field_errors { width: [message] } for a generated save of width 101, writing nothing" do
      expect { save_generated(width: 101) }.not_to change(MapState, :count)

      expect_field_errors(%w[width])
    end

    it "answers 422 with field_errors { width: [message] } for an empty grid of width 101, writing nothing" do
      expect { save_empty(width: 101, height: 15) }.not_to change(MapState, :count)

      expect_field_errors(%w[width])
    end

    {
      "ambiance" => { ambiance: "nowhere" },
      "seed" => { seed: "abc" },
      "height" => { height: 101 },
      "cities" => { cities: -1 },
      "density" => { density: -1 }
    }.each do |key, override|
      it "names the field #{key} in field_errors when only #{key} is refused (preview and generated save)" do
        preview(settings.merge(override))
        expect_field_errors([ key ])

        save_generated(**override)
        expect_field_errors([ key ])
      end
    end

    it "names the field seed in field_errors when the seed is missing from a generated save" do
      save_map(settings.except(:seed).merge(mode: "generated"))

      expect_field_errors(%w[seed])
    end

    it "never echoes an unknown request parameter as a key of field_errors (allowlist)" do
      preview(settings.merge(width: 101, email: "x", party_id: other_party.id, cells: "forged"))

      expect_field_errors(%w[width])
      expect(json_body["field_errors"].keys - field_keys).to be_empty
    end
  end

  describe "criterion 3: Étant donné le MJ / Quand il envoie en une seule demande une hauteur de 0, 3 villes et une " \
           "densité de 101 / Alors `field_errors` contient exactement les clés `height`, `cities` et `density`, " \
           "chacune avec au moins un message en français, et aucune autre clé" do
    before { sign_in_via_form(email: game_master.email) }

    it "gives exactly the keys height, cities and density for a preview" do
      expect { preview(settings.merge(height: 0, cities: 3, density: 101)) }.not_to change(MapState, :count)

      expect_field_errors(%w[height cities density])
      expect(json_body["errors"]).to match_array([ message_for("height"), message_for("cities"), message_for("density") ])
    end

    it "gives exactly the keys height, cities and density for a generated save, writing nothing" do
      expect { save_generated(height: 0, cities: 3, density: 101) }.not_to change(MapState, :count)

      expect_field_errors(%w[height cities density])
    end
  end

  describe "criterion 4: Étant donné le MJ d'une partie qui a déjà sa carte / Quand il tente d'enregistrer une seconde " \
           "carte / Alors la demande est refusée comme aujourd'hui, `errors` porte le message, et aucune clé de champ " \
           "n'est inventée dans `field_errors`" do
    let!(:existing) { create(:map_state, party: party, width: 6, height: 4) }

    before { sign_in_via_form(email: game_master.email) }

    it "refuses a second generated map with the message in errors and no field key, the existing map unchanged" do
      before_snapshot = snapshot
      save_generated

      expect(response).to have_http_status(:conflict)
      expect(json_body["errors"]).to eq([ I18n.t("parties.map.errors.already_exists") ])
      expect_no_field_errors(json_body)
      expect(snapshot).to eq(before_snapshot)
    end

    it "refuses a second empty grid with the message in errors and no field key" do
      save_empty(width: 20, height: 15)

      expect(response).to have_http_status(:conflict)
      expect(json_body["errors"]).to eq([ I18n.t("parties.map.errors.already_exists") ])
      expect_no_field_errors(json_body)
    end
  end

  describe "criterion 5: Étant donné le MJ qui envoie des réglages valides (1 × 1 et 100 × 100 compris) / Quand il " \
           "demande l'aperçu puis l'enregistrement / Alors les réponses de succès sont inchangées, sans `field_errors` " \
           "ni `errors`" do
    before { sign_in_via_form(email: game_master.email) }

    [ [ 1, 1, 0 ], [ 100, 100, 2 ], [ 20, 15, 2 ] ].each do |width, height, cities|
      it "answers the preview then the save of #{width} x #{height} with the unchanged success bodies" do
        preview(settings.merge(width: width, height: height, cities: cities))
        expect(response).to have_http_status(:ok)
        expect(json_body.keys).to match_array(%w[seed width height cells])

        save_generated(width: width, height: height, cities: cities)
        expect(response).to have_http_status(:created)
        expect(json_body.keys).to match_array(%w[width height cells start_points])
        expect(MapState.where(party_id: party.id).pluck(:width, :height)).to eq([ [ width, height ] ])
      end
    end

    it "answers an empty grid of 100 x 100 with the unchanged success body" do
      save_empty(width: 100, height: 100)

      expect(response).to have_http_status(:created)
      expect(json_body.keys).to match_array(%w[width height cells start_points])
    end
  end
end
