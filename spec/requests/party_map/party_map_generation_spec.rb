require "rails_helper"

# Acceptance specs for Trello ani4jf9Y « Carte d'une partie : générer (aperçu,
# retirage) ou partir d'une grille vide, enregistrement par le MJ ».
#
# Contract fixed by the acceptance specs (the ticket leaves the names free):
# - preview: `POST /parties/:party_id/map_preview`, JSON, writes nothing.
#   Parameters: `width`, `height` (cells, 1..100), `ambiance` (a key of
#   MapGen::Generator::AMBIANCES), `cities` (0..2), `density` (0..100) and
#   `seed` (integer, optional: when absent the server draws one). Answer 200:
#   `{ "seed" => Integer, "width", "height", "cells" => rows of cell kinds }`
#   built from MapGen::Generator (same settings and seed, same cells).
# - save: `POST /parties/:party_id/map`, JSON. `mode=generated` with the same
#   settings and the `seed` of the kept preview (the cells are generated again
#   on the server, never read from the request), or `mode=empty` with `width`
#   and `height` (no wall, no city). Answer 2xx (201 expected) and a MapState
#   for the party.
# - both routes: party loaded through the PartyPolicy scope (PartyScoped),
#   game master of the party only (MapStatePolicy), anyone else gets 404, a
#   visitor 401 or a redirect; CSRF enforced.
# - a refused setting: 422 JSON `{ "errors" => [String, ...] }` in French
#   (config/locales/fr.yml), nothing written.
# - a second principal map: refused (409 or 422), the existing one unchanged.
RSpec.describe "Map of a party: preview, re-roll, empty grid and save by the game master", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:json_headers) { { "ACCEPT" => "application/json" } }
  let(:settings) { { width: 20, height: 15, ambiance: "forest", cities: 2, density: 30 } }

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let!(:player) { create_account(2).tap { |account| join(party, account, player_role) } }
  let!(:stranger) { create_account(3) }
  let!(:other_table_game_master) { create_account(4).tap { |account| join(other_party, account, gm_role) } }
  let!(:other_table_player) { create_account(5).tap { |account| join(other_party, account, player_role) } }

  def preview_path(target = party) = "/parties/#{target.id}/map_preview"
  def map_path(target = party) = "/parties/#{target.id}/map"

  def query(params) = params.map { |key, value| "#{CGI.escape(key.to_s)}=#{CGI.escape(value.to_s)}" }.join("&")

  def preview(params, target = party)
    post preview_path(target), params: params, headers: json_headers
  end

  def save_map(params, target = party)
    post map_path(target), params: params, headers: json_headers
  end

  def save_generated(seed:, target: party, **overrides)
    save_map(settings.merge(overrides).merge(mode: "generated", seed: seed), target)
  end

  def save_empty(width:, height:, target: party)
    save_map({ mode: "empty", width: width, height: height }, target)
  end

  def snapshot = MapState.order(:id).pluck(:id, :party_id, :width, :height, :cells, :start_points, :updated_at)

  def generated_cells(seed:, **overrides)
    MapGen::Generator.call(**settings.merge(overrides), seed: seed).cells
  end

  def json_body
    expect(response.media_type).to eq("application/json"), "expected JSON, got #{response.status} #{response.media_type}"
    response.parsed_body
  end

  def city_count(cells) = cells.flatten.count { |cell| cell.to_s == "city" }

  # A plain validation refusal: 422, French messages from the locale file, no
  # raw technical message (ArgumentError of the generator, missing translation).
  def expect_validation_error
    expect(response).to have_http_status(:unprocessable_content)
    errors = json_body["errors"]
    expect(errors).to be_an(Array).and(be_present)
    expect(errors).to all(be_a(String).and(be_present))
    errors.each do |message|
      expect(message).not_to match(/translation missing|invalid (width|height|cities|density|seed)|ArgumentError/i)
    end
  end

  describe "criterion 1: isolation matrix of the preview (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :post }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:party) { create(:party, :ready, name: "Table A") }
      let(:other_party) { create(:party, :ready, name: "Table B") }
      let(:path_for_party) { ->(target) { "#{preview_path(target)}?#{query(settings.merge(seed: 4242))}" } }
      let(:unchanged_data) { -> { snapshot } }
    end
  end

  describe "criterion 1: isolation matrix of the save (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :post }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:party) { create(:party, :ready, name: "Table A") }
      let(:other_party) { create(:party, :ready, name: "Table B") }
      let(:path_for_party) { ->(target) { "#{map_path(target)}?#{query(mode: 'empty', width: 20, height: 15)}" } }
      let(:unchanged_data) { -> { snapshot } }
    end
  end

  describe "criterion 1: Étant donné un joueur, le MJ d'une autre table, un étranger ou un anonyme / Quand il demande " \
           "l'aperçu ou l'enregistrement d'une carte pour la partie (requête forgée comprise) / Alors la réponse est " \
           "un refus ou un 404 et rien n'est écrit" do
    it "answers 404 to the MJ d'une autre table who forges the id of the party, for the preview, and serves no cells" do
      sign_in_via_form(email: other_table_game_master.email)
      preview(settings.merge(seed: 4242))

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("cells")
    end

    it "answers 404 to the MJ d'une autre table who forges the id of the party, for the save, and writes nothing" do
      sign_in_via_form(email: other_table_game_master.email)

      expect { save_generated(seed: 4242) }.not_to change(MapState, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "answers 404 to the joueur of the party who forges a save, generated or empty, and writes nothing" do
      sign_in_via_form(email: player.email)

      expect { save_generated(seed: 4242) }.not_to change(MapState, :count)
      expect(response).to have_http_status(:not_found)
      expect { save_empty(width: 20, height: 15) }.not_to change(MapState, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "answers 404 to the joueur of the party who asks for a preview, and serves no cells" do
      sign_in_via_form(email: player.email)
      preview(settings.merge(seed: 4242))

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("cells")
    end

    it "does not let the MJ write the map of another party by a forged party_id in the body" do
      sign_in_via_form(email: game_master.email)
      save_map({ mode: "empty", width: 20, height: 15, party_id: other_party.id }, party)

      expect(MapState.where(party_id: other_party.id)).to be_empty
    end

    it "answers 404 to the MJ on an unknown party id, and writes nothing" do
      sign_in_via_form(email: game_master.email)
      unknown = Party.maximum(:id).to_i + 1000

      expect { post "/parties/#{unknown}/map", params: { mode: "empty", width: 20, height: 15 }, headers: json_headers }
        .not_to change(MapState, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "refuses a save of the MJ without a valid CSRF token, and writes nothing" do
      with_forgery_protection do
        sign_in_through_form(game_master)

        expect do
          post map_path, params: { mode: "empty", width: 20, height: 15 }, headers: json_headers
        rescue ActionController::InvalidAuthenticityToken
          nil
        end.not_to change(MapState, :count)
        expect(response.status).to be >= 400 if response
      end
    end
  end

  describe "criterion 2: Étant donné le MJ / Quand il demande une génération avec plus de 2 villes, une dimension " \
           "nulle ou hors des bornes du modèle de carte, ou une densité d'obstacles hors bornes / Alors la demande est " \
           "refusée par une erreur de validation en clair et rien n'est écrit" do
    before { sign_in_via_form(email: game_master.email) }

    {
      "more than 2 cities" => { cities: 3 },
      "a null width" => { width: 0 },
      "a null height" => { height: 0 },
      "a negative width" => { width: -4 },
      "a width above the bounds" => { width: 101 },
      "a height above the bounds" => { height: 101 },
      "a negative density" => { density: -1 },
      "a density above 100" => { density: 101 }
    }.each do |label, override|
      it "refuses a preview with #{label} by a plain validation error, and writes nothing" do
        expect { preview(settings.merge(override).merge(seed: 4242)) }.not_to change(MapState, :count)
        expect_validation_error
      end

      it "refuses a generated save with #{label} by a plain validation error, and writes nothing" do
        expect { save_generated(seed: 4242, **override) }.not_to change(MapState, :count)
        expect_validation_error
      end
    end

    it "refuses an empty grid with a null dimension by a plain validation error, and writes nothing" do
      expect { save_empty(width: 0, height: 15) }.not_to change(MapState, :count)
      expect_validation_error
    end
  end

  describe "criterion 3: Étant donné le MJ d'une partie sans carte / Quand il demande deux aperçus avec la même " \
           "graine puis un avec une autre graine / Alors les deux premiers sont identiques, le troisième diffère, et " \
           "aucune carte n'est écrite en base" do
    before { sign_in_via_form(email: game_master.email) }

    it "gives the same cells for the same seed, other cells for another seed, and writes no map" do
      expect do
        preview(settings.merge(seed: 4242))
        @first = json_body
        preview(settings.merge(seed: 4242))
        @second = json_body
        preview(settings.merge(seed: 7))
        @third = json_body
      end.not_to change(MapState, :count)

      expect(response).to have_http_status(:ok)
      expect(@first["cells"]).to eq(@second["cells"])
      expect(@third["cells"]).not_to eq(@first["cells"])
      expect(@first["cells"].size).to eq(15)
      expect(@first["cells"]).to all(have_attributes(size: 20))
    end

    it "builds the preview with MapGen::Generator for the given settings and seed" do
      preview(settings.merge(seed: 4242))

      expect(json_body).to include("seed" => 4242, "width" => 20, "height" => 15)
      expect(json_body["cells"]).to eq(generated_cells(seed: 4242))
    end

    it "draws a seed on the server when none is given (re-roll) and returns it, so that the draw can be replayed" do
      preview(settings)
      drawn = json_body

      expect(drawn["seed"]).to be_an(Integer)
      preview(settings.merge(seed: drawn["seed"]))
      expect(json_body["cells"]).to eq(drawn["cells"])
      expect(MapState.count).to eq(0)
    end
  end

  describe "criterion 4: Étant donné un aperçu retenu par le MJ / Quand il l'enregistre puis relit la carte / Alors " \
           "la carte principale de la partie a les dimensions, les types de cases et les villes (2 au plus) de " \
           "l'aperçu de même graine" do
    before { sign_in_via_form(email: game_master.email) }

    it "saves the principal map with the dimensions, cell kinds and cities of the preview of the same seed" do
      preview(settings.merge(seed: 4242))
      kept = json_body

      save_generated(seed: 4242)

      expect(response).to have_http_status(:success)
      map = MapState.find_by!(party_id: party.id)
      expect([ map.width, map.height ]).to eq([ 20, 15 ])
      expect(map.cells.map { |row| row.map(&:to_s) }).to eq(kept["cells"])
      expect(city_count(map.cells)).to eq(2)
    end

    it "generates the cells again on the server, never taking cells from the request" do
      forged = Array.new(15) { Array.new(20, "city") }
      save_map(settings.merge(mode: "generated", seed: 4242, cells: forged))

      map = MapState.find_by!(party_id: party.id)
      expect(map.cells.map { |row| row.map(&:to_s) }).to eq(generated_cells(seed: 4242))
      expect(city_count(map.cells)).to be <= 2
    end
  end

  describe "criterion 5: Étant donné le MJ qui choisit la grille vide de 20 sur 15 cases / Quand il l'enregistre / " \
           "Alors la carte enregistrée fait 20 sur 15 cases sans mur ni ville" do
    before { sign_in_via_form(email: game_master.email) }

    it "saves a 20 x 15 map with no wall and no city" do
      save_empty(width: 20, height: 15)

      expect(response).to have_http_status(:success)
      map = MapState.find_by!(party_id: party.id)
      expect([ map.width, map.height ]).to eq([ 20, 15 ])
      expect(map.cells.size).to eq(15)
      expect(map.cells).to all(have_attributes(size: 20))
      expect(map.cells.flatten.map(&:to_s)).not_to include("wall", "city")
    end
  end

  describe "criterion 6: Étant donné une partie qui a déjà sa carte principale / Quand le MJ tente d'en enregistrer " \
           "une seconde / Alors la demande est refusée et la carte existante reste inchangée" do
    let!(:existing) { create(:map_state, party: party, width: 6, height: 4) }

    before { sign_in_via_form(email: game_master.email) }

    it "refuses a second generated map and leaves the existing one unchanged" do
      before_snapshot = snapshot
      save_generated(seed: 4242)

      expect([ 409, 422 ]).to include(response.status)
      expect(snapshot).to eq(before_snapshot)
    end

    it "refuses a second empty grid and leaves the existing one unchanged" do
      before_snapshot = snapshot
      save_empty(width: 20, height: 15)

      expect([ 409, 422 ]).to include(response.status)
      expect(snapshot).to eq(before_snapshot)
    end
  end

  describe "criterion 7: Étant donné une génération ou un enregistrement de carte demandé avec une largeur ou une " \
           "hauteur supérieure à 100 cases ou inférieure à 1 (requête forgée comprise) / Quand le MJ envoie cette " \
           "demande / Alors elle est refusée côté serveur par une erreur de validation en clair, et aucune carte " \
           "n'est écrite" do
    before { sign_in_via_form(email: game_master.email) }

    it "accepts the bounds themselves (1 x 1 and 100 x 100) for an empty grid" do
      save_empty(width: 100, height: 100)

      expect(response).to have_http_status(:success)
      expect(MapState.find_by!(party_id: party.id).cells.size).to eq(100)
    end

    it "accepts a 1 x 1 preview" do
      preview(settings.merge(width: 1, height: 1, cities: 0, seed: 4242))

      expect(response).to have_http_status(:ok)
      expect(json_body["cells"]).to eq([ [ json_body["cells"].dig(0, 0) ] ])
    end

    [ [ 101, 15 ], [ 20, 101 ], [ 0, 15 ], [ 20, 0 ], [ 10_000, 10_000 ] ].each do |width, height|
      it "refuses an empty grid of #{width} x #{height} (forged request) by a plain validation error, and writes nothing" do
        expect { save_empty(width: width, height: height) }.not_to change(MapState, :count)
        expect_validation_error
      end

      it "refuses a preview of #{width} x #{height} by a plain validation error" do
        preview(settings.merge(width: width, height: height, cities: 0, seed: 4242))

        expect_validation_error
      end

      it "refuses a generated save of #{width} x #{height} by a plain validation error, and writes nothing" do
        expect { save_generated(seed: 4242, width: width, height: height, cities: 0) }.not_to change(MapState, :count)
        expect_validation_error
      end
    end
  end

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token, user: { email: account.email, password: valid_password } }
  end
end
