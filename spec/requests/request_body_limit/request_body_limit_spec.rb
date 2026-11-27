require "rails_helper"
require "json"

# Acceptance specs for Trello bsgteaoX « Limiter la taille du corps des
# requêtes HTTP (413 au-delà) ». Contract at the top of
# spec/support/request_body_limit_helpers.rb.
RSpec.describe "Limit on the size of the HTTP request body", :map_editor, :request_body_limit, type: :request do
  include AccountsHelpers

  let!(:account) { create(:user) }

  around { |example| with_forgery_protection { example.run } }

  describe "Étant donné une requête POST dont le corps dépasse la limite documentée / Quand elle est envoyée à " \
           "n'importe quelle route de l'application / Alors la réponse est 413 et aucun contrôleur n'est exécuté " \
           "(aucune ligne créée ni modifiée, aucune action journalisée côté contrôleur)" do
    it "answers 413 to an oversized sign-in form, runs no controller and signs nobody in" do
      body = form_body_of(max_bytes + 1, sign_in_fields(account, csrf_token_from("/users/sign_in")))

      started = controller_actions_during { post_raw_form("/users/sign_in", body) }

      expect(response).to have_http_status(:content_too_large)
      expect(started).to be_empty
      expect(signed_in?).to be(false)
    end

    it "answers 413 to an oversized join by code, runs no controller and creates no membership" do
      invitation = create(:party_invitation, :code)
      sign_in_through_form(account)
      body = form_body_of(max_bytes + 1, "authenticity_token" => session_csrf_token, "code" => invitation.code)

      expect do
        started = controller_actions_during { post_raw_form("/parties/join", body) }
        expect(started).to be_empty
      end.not_to change(PartyMembership, :count)
      expect(response).to have_http_status(:content_too_large)
    end

    it "answers 413 to an oversized map edit of the game master, runs no controller and changes no cell" do
      party = create(:party, :ready)
      game_master = gm_of_party(party)
      map = create(:map_state, party: party, width: 10, height: 10, cells: editor_grid(10, 10))
      before = stored_map(map)
      sign_in_through_form(game_master)
      token = session_csrf_token
      body = json_body_of(max_bytes + 1, changes: [ { x: 1, y: 1, kind: "wall" } ])

      started = controller_actions_during do
        patch map_path(party), params: body,
                               headers: { "CONTENT_TYPE" => "application/json", "X-CSRF-Token" => token }
      end

      expect(response).to have_http_status(:content_too_large)
      expect(started).to be_empty
      expect(stored_map(map)).to eq(before)
    end

    it "answers 413 on a route that does not exist instead of routing it (404)" do
      started = controller_actions_during { post_raw_form("/no-such-route", form_body_of(max_bytes + 1, {})) }

      expect(response).to have_http_status(:content_too_large)
      expect(started).to be_empty
    end
  end

  describe "Étant donné une requête dont le corps fait exactement la limite, puis une requête de 1 octet de plus / " \
           "Quand elles sont envoyées / Alors la première est acceptée (traitée normalement) et la seconde reçoit " \
           "413 (test de la frontière)" do
    it "signs the account in with a sign-in form of exactly the limit" do
      body = form_body_of(max_bytes, sign_in_fields(account, csrf_token_from("/users/sign_in")))
      expect(body.bytesize).to eq(max_bytes)

      post_raw_form("/users/sign_in", body)

      expect(response).to have_http_status(:redirect)
      expect(signed_in?).to be(true)
    end

    it "answers 413 to the same sign-in form one byte longer and signs nobody in" do
      body = form_body_of(max_bytes + 1, sign_in_fields(account, csrf_token_from("/users/sign_in")))
      expect(body.bytesize).to eq(max_bytes + 1)

      post_raw_form("/users/sign_in", body)

      expect(response).to have_http_status(:content_too_large)
      expect(signed_in?).to be(false)
    end
  end

  describe "Étant donné une requête normale (formulaire de connexion, mutation JSON de l'éditeur de carte avec une " \
           "grille de 100 × 100 cases, la plus grande autorisée) / Quand elle est envoyée avec un jeton CSRF valide / " \
           "Alors elle passe la limite et reçoit sa réponse habituelle (pas de 413)" do
    let(:party) { create(:party, :ready) }
    let!(:game_master) { gm_of_party(party) }
    let!(:map) do
      create(:map_state, party: party, width: MapState::MAX_SIZE, height: MapState::MAX_SIZE,
                         cells: editor_grid(MapState::MAX_SIZE, MapState::MAX_SIZE))
    end
    # Every cell of the largest grid in one batch, with the longest cell kind.
    let(:full_batch) do
      kind = (MapState::CELL_KINDS - %w[empty city]).max_by(&:length)
      cells = (0...MapState::MAX_SIZE).to_a.product((0...MapState::MAX_SIZE).to_a)
      { changes: cells.map { |x, y| { x: x, y: y, kind: kind } } }
    end

    it "signs the account in through the usual sign-in form" do
      sign_in_through_form(account)

      expect(response).to have_http_status(:redirect)
      expect(signed_in?).to be(true)
    end

    it "keeps a 10 000-change edit of a 100 x 100 map under RequestBodyLimit::MAX_BYTES" do
      expect(full_batch[:changes].size).to eq(10_000)
      expect(JSON.generate(full_batch).bytesize).to be < max_bytes
    end

    it "applies a 10 000-change edit of a 100 x 100 map sent by the game master (200, every cell written)" do
      sign_in_through_form(game_master)
      patch_map(party, full_batch)

      expect(response).to have_http_status(:ok)
      kind = full_batch[:changes].first[:kind]
      expect(map.reload.cells.flatten).to all(eq(kind))
    end
  end

  describe "Étant donné un corps annonçant une taille excessive par l'en-tête Content-Length, ou envoyé en morceaux " \
           "(chunked) sans longueur annoncée / Quand il dépasse la limite / Alors il est refusé en 413 dans les deux " \
           "cas, sans lire l'ensemble du corps en mémoire" do
    it "refuses an announced Content-Length above the limit with 413 without reading the body or running a controller" do
      input = RequestBodyLimitHelpers::CountingInput.new(max_bytes * 4)

      status = nil
      started = controller_actions_during { status = call_application_with(input, content_length: max_bytes * 4) }

      expect(status).to eq(413)
      expect(input.bytes_read).to eq(0)
      expect(started).to be_empty
    end

    it "refuses a chunked body above the limit with 413 after reading at most a little past the limit" do
      input = RequestBodyLimitHelpers::CountingInput.new(max_bytes * 10)

      status = nil
      started = controller_actions_during { status = call_application_with(input, content_length: nil) }

      expect(status).to eq(413)
      expect(input.bytes_read).to be < max_bytes * 2
      expect(started).to be_empty
    end

    it "lets a small chunked body through to the application (no blanket refusal of chunked bodies)" do
      input = RequestBodyLimitHelpers::CountingInput.new(64)

      status = call_application_with(input, content_length: nil, path: "/no-such-route")

      expect(status).to eq(404)
    end
  end

  describe "Étant donné la limite retenue / Quand on lit docs/securite.md et la configuration (Thruster ou " \
           "middleware) / Alors la valeur y est documentée et identique à celle de la configuration" do
    it "defines RequestBodyLimit::MAX_BYTES as a positive number of bytes" do
      expect(max_bytes).to be_an(Integer).and(be_positive)
    end

    it "mounts RequestBodyLimit in the middleware stack before any body parsing (Rack::MethodOverride)" do
      stack = Rails.application.middleware.map(&:klass)

      expect(stack).to include(RequestBodyLimit)
      expect(stack.index(RequestBodyLimit)).to be < stack.index(Rack::MethodOverride)
    end

    it "states the value of RequestBodyLimit::MAX_BYTES in docs/securite.md" do
      document = read_repository_file("docs/securite.md")
      digits = document.scan(/\d[\d   .]*\d|\d/).map { |number| number.gsub(/[   .]/, "").to_i }
      in_bytes = digits.include?(max_bytes)
      in_megabytes = document.scan(/(\d+(?:[.,]\d+)?)\s*(Mio|MiB|Mo|MB)\b/).any? do |amount, unit|
        factor = unit.start_with?("Mi") ? 1024 * 1024 : 1_000_000
        (amount.tr(",", ".").to_f * factor).round == max_bytes ||
          (amount.tr(",", ".").to_f * 1024 * 1024).round == max_bytes
      end

      expect(document).to include("RequestBodyLimit")
      expect(in_bytes || in_megabytes).to be(true), "docs/securite.md does not state #{max_bytes} bytes"
    end
  end
end
