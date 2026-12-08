# Helpers for the acceptance specs of the server side of the map editor
# (Trello VFfj8NtG "Éditeur de carte (serveur) : le MJ modifie les cases
# (terrain, mur, ville, bâtiment, gomme) et le point de départ").
#
# Contract fixed by the acceptance specs (the ticket leaves the names free, the specs need
# fixed ones):
# - route `PATCH /parties/:party_id/map`, JSON body, a mutation (CSRF, Pundit
#   MapStatePolicy#update?), reserved to the game master of the party; the
#   party is loaded through the PartyPolicy scope (PartyScoped): 404 for a
#   stranger, a player of another party, the game master of another party and
#   a player of the party; 404 when the party has no map yet; a visitor is
#   redirected to the sign-in page; a closed party answers 403 (existing
#   read-only lock). Success is a 2xx answer;
# - body: `changes` (optional), an array of `{ "x", "y", "kind" }` (x =
#   column, y = row, row 0 on top; kind one of MapState::CELL_KINDS, "empty"
#   being the eraser), and / or `start_point` (optional), an `[x, y]` pair
#   that replaces the start point of the map. Every other parameter is
#   ignored, except `width` / `height` (below);
# - the batch is all or nothing: a cell outside the grid, an unknown kind,
#   more than 2 cities, a start point outside the grid or on a wall, a
#   `width` or `height` outside 1..100 => 422 JSON `{ "errors" => [String] }`
#   in French (config/locales/fr.yml), nothing written, nothing broadcast;
# - when the start point is set, the sheets of the party without pawn get one
#   through `TokenPosition.place_missing!(map)` in the same transaction; a
#   sheet that cannot be placed => 422 with
#   `I18n.t("parties.map.errors.no_free_cell")`, start point, cells and pawns
#   unchanged;
# - after a successful edit, one message
#   `{ "event" => "map_updated", "map" => <projection> }` is broadcast on
#   "party:<id>:gm" (GmProjection.map_state) and, only when the map is
#   published, on "party:<id>:table" (TableProjection.map_state: never the
#   start point). An unpublished map is broadcast to the game master only.
module MapEditorHelpers
  include ActiveSupport::Testing::TimeHelpers
  include ActionCable::TestHelper

  def map_path(party) = "/parties/#{party.id}/map"
  def table_stream_of(party) = "party:#{party.id}:table"
  def gm_stream_of(party) = "party:#{party.id}:gm"

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  # A valid CSRF token for the current session.
  def session_csrf_token(signed_in: true)
    get(signed_in ? "/users/edit" : "/users/sign_in")
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends an edit batch (+body+ Hash and / or keyword fields such as
  # changes: / start_point:) as the current session, JSON body. +token+ nil: a
  # fresh valid token; :none: no token header at all.
  def patch_map(party, body = {}, token: nil, **fields)
    body = body.merge(fields)
    token = session_csrf_token if token.nil?
    headers = {}
    headers["X-CSRF-Token"] = token unless token == :none
    patch map_path(party), params: body, headers: headers, as: :json
  end

  # The same batch sent by a visitor, as an HTML form post.
  def patch_map_as_visitor(party, body)
    token = session_csrf_token(signed_in: false)
    patch map_path(party), params: body.merge(authenticity_token: token)
  end

  def gm_of_party(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }
  def player_of_party(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  # A width x height grid of empty cells where +marks+ ({[x, y] => kind})
  # carry the given kinds.
  def editor_grid(width, height, marks = {})
    Array.new(height) { Array.new(width) { "empty" } }.tap do |rows|
      marks.each { |(x, y), kind| rows[y][x] = kind }
    end
  end

  # Cells, start point and dimensions as stored in the database.
  def stored_map(map)
    MapState.where(id: map.id).pick(:width, :height, :cells, :start_points, :published_at, :party_id)
  end

  def pawn_snapshot = TokenPosition.order(:id).pluck(:id, :map_state_id, :character_id, :x, :y, :updated_at)

  def editor_messages(stream)
    broadcasts(stream).map { |raw| JSON.parse(raw) }.select { |message| message["event"] == "map_updated" }
  end

  def json_of(value) = JSON.parse(JSON.generate(value))

  # Every key of a parsed JSON value, at any depth.
  def deep_keys(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { |item| deep_keys(item) }
    when Array then value.flat_map { |item| deep_keys(item) }
    else []
    end
  end

  # 422 JSON whose French errors (config/locales/fr.yml, no missing
  # translation) match +pattern+.
  def expect_refused_with(pattern)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.media_type).to eq("application/json")
    errors = response.parsed_body["errors"]
    expect(errors).to be_an(Array).and(be_present).and(all(be_a(String)))
    expect(errors.join(" ")).not_to match(/translation missing|translation_missing/i)
    expect(errors.join(" ")).to match(pattern)
  end
end

RSpec.configure { |config| config.include MapEditorHelpers, map_editor: true }
