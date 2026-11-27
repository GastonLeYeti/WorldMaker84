# Helpers for the acceptance specs of the explicit publication of the map
# (Trello ULioS5NQ "Publication explicite de la carte : non publiée à la
# création, invisible des joueurs, publiée par le MJ seul").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - column `map_states.published_at` (datetime, NULL by default: NULL means
#   "non publiée"); `MapState#published?` is true once it is set. Every map is
#   created unpublished, whether generated or an empty grid, and a direct
#   insertion that omits the column stores an unpublished map;
# - route `POST /parties/:party_id/map/publish`: a mutation (CSRF, Pundit),
#   reserved to the game master of the party; the party is loaded through the
#   PartyPolicy scope (PartyScoped): 404 for a stranger, a member of another
#   party, the game master of another party, and 404 for a player of the
#   party too (the table does not reveal the rights of its game master); a
#   visitor is redirected to the sign-in page; a request without a valid CSRF
#   token is refused. Success is a 2xx answer, JSON accepted;
# - on publication, one message is broadcast on "party:<id>:table":
#   `{ "event" => "map_published", "map" => TableProjection.map_state(map) }`
#   (the game master stream may receive a message too, never required);
# - publishing an already published map answers 2xx, keeps `published_at`
#   unchanged and broadcasts nothing on any stream of the party;
# - PartyChannel: as long as the map is unpublished, the initial state sent to
#   a player is `{ "event" => "initial_state", "map" => nil }` (the same as a
#   party without map), the game master keeps GmProjection.map_state(map); no
#   HTTP answer to a player carries any map data before publication.
module MapPublicationHelpers
  include ActiveSupport::Testing::TimeHelpers
  include ActionCable::TestHelper

  # Keys that would carry map data (grid, kinds, start point, pawns).
  MAP_DATA_KEYS = %w[width height cells start_points tokens token_positions pawns map_state].freeze
  # Markers of map data in an HTML or JSON body (escaped JSON included).
  MAP_DATA_MARKERS = /cells|start_points|token_position|pawns|map_state/

  def publish_path(party) = "/parties/#{party.id}/map/publish"
  def table_stream_of(party) = "party:#{party.id}:table"
  def gm_stream_of(party) = "party:#{party.id}:gm"

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  # A valid token for the current session: the account page once signed in,
  # the sign-in page for a visitor.
  def session_csrf_token(signed_in: true)
    get(signed_in ? "/users/edit" : "/users/sign_in")
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends the publication as the current session. +token+ nil: a fresh valid
  # token; :none: no token header at all.
  def post_publish(party, token: nil, json: true, signed_in: true)
    token = session_csrf_token(signed_in: signed_in) if token.nil?
    headers = {}
    headers["ACCEPT"] = "application/json" if json
    headers["X-CSRF-Token"] = token unless token == :none
    post publish_path(party), headers: headers
  end

  def gm_of_party(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }
  def player_of_party(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  # A 5 x 3 unpublished map with every cell kind and a start point.
  def unpublished_map_for(party)
    cells = Array.new(3) { Array.new(5) { "empty" } }
    cells[0][1] = "wall"
    cells[1][3] = "city"
    cells[2][4] = "building"
    cells[2][0] = "terrain"
    create(:map_state, party: party, width: 5, height: 3, cells: cells, start_points: [ [ 2, 1 ] ])
  end

  def published_now?(map) = MapState.find(map.id).published?

  # Every key of a parsed JSON value, at any depth.
  def deep_keys(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { |item| deep_keys(item) }
    when Array then value.flat_map { |item| deep_keys(item) }
    else []
    end
  end
end

RSpec.configure { |config| config.include MapPublicationHelpers, map_publication: true }
