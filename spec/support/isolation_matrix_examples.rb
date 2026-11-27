# Shared examples "une ressource cloisonnée à la partie": the mandatory
# isolation test of every route that exposes a party resource
# (docs/strategie-tests.md). It runs one request per profile of the matrix
# against the route under test:
#
# - anonyme                       redirected to the sign-in page (HTML) or 401 (JSON)
# - étranger                      no membership anywhere: 404
# - joueur d'une autre table      member of another party only: 404
# - joueur                        member of the party: success, or 404 when gm_only
# - MJ                            game master of the party: success
# - ressource d'une autre partie  a resource of another party requested under
#                                 the URL of an accessible party: 404 (optional)
#
# Parameters, overridden with `let` in the including context:
# - request_verb               :get, :post, :patch or :delete
# - request_format             :html (default) or :json
# - path_for_party             ->(party) { path of the resource of that party }
# - allowed_roles              :members (default) or :gm_only
# - unchanged_data             -> { value }, read before and after a refused
#                              mutation; required for every verb but :get
# - other_party_resource_path  ->(party, other_party) { path, under the URL of
#                              party, of a resource of other_party } (optional)
#
# The examples provide `party`, `other_party`, `game_master`, `player`,
# `stranger`, `other_table_player` and sign in through the real form, with a
# valid CSRF token on every mutation (forgery protection is enabled).
RSpec.shared_examples "une ressource cloisonnée à la partie" do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:request_format) { :html }
  let(:allowed_roles) { :members }
  let(:unchanged_data) { nil }
  let(:other_party_resource_path) { nil }

  let(:party) { create_party("Table A") }
  let(:other_party) { create_party("Table B") }
  let(:game_master) { create_account.tap { |account| join(party, account, gm_role) } }
  let(:player) { create_account.tap { |account| join(party, account, player_role) } }
  let(:stranger) { create_account }
  let(:other_table_player) { create_account.tap { |account| join(other_party, account, player_role) } }
  let(:other_table_game_master) { create_account.tap { |account| join(other_party, account, gm_role) } }
  # Game master of the party and player of the other one (a party has a single
  # game master): it must still not reach a resource of the other party.
  let(:member_of_both_tables) { game_master.tap { |account| join(other_party, account, player_role) } }

  around { |example| with_forgery_protection { example.run } }

  before do
    # Every party holds a game master and a player.
    [ game_master, player, other_table_game_master, other_table_player, stranger ]
  end

  def matrix_headers(token)
    headers = {}
    headers["ACCEPT"] = "application/json" if request_format == :json
    headers["X-CSRF-Token"] = token if token
    headers
  end

  def csrf_meta_token = response.body[/name="csrf-token" content="([^"]+)"/, 1]

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  # A valid token for the current session (the sign-in page for a visitor, the
  # account page once signed in).
  def current_csrf_token(account)
    get(account ? "/users/edit" : "/users/sign_in")
    csrf_meta_token
  end

  def perform_matrix_request(path, account)
    sign_in_through_form(account) if account
    token = request_verb == :get ? nil : current_csrf_token(account)
    send(request_verb, path, headers: matrix_headers(token))
  end

  def mutation? = request_verb != :get

  # Runs the request as +account+ (nil: visitor) and checks the data read by
  # `unchanged_data` is the same afterwards when +refused+.
  def request_as(account, path, refused:)
    raise ArgumentError, "unchanged_data is required for a #{request_verb} route" if mutation? && unchanged_data.nil?

    before_value = unchanged_data&.call if refused
    perform_matrix_request(path, account)
    expect(unchanged_data.call).to eq(before_value), "the data changed on a refused #{request_verb}" if refused && mutation?
  end

  def expect_refusal_as(account, path = path_for_party.call(party))
    request_as(account, path, refused: true)
    return expect_sign_in_required if account.nil?

    expect(response).to have_http_status(:not_found)
  end

  def expect_sign_in_required
    expect(response.status == 401 || response.redirect?).to be(true),
                                                            "expected a redirect or 401 for a visitor, got #{response.status}"
  end

  def expect_success_as(account)
    request_as(account, path_for_party.call(party), refused: false)
    expect(response).to have_http_status(:success)
  end

  describe "profile anonyme" do
    it "is refused (redirect or 401) for the anonyme visitor, and nothing changes" do
      expect_refusal_as(nil)
    end
  end

  describe "profile étranger" do
    it "gets 404 for the étranger who belongs to no party, and nothing changes" do
      expect_refusal_as(stranger)
    end
  end

  describe "profile joueur d'une autre table" do
    it "gets 404 for the joueur d'une autre table, and nothing changes" do
      expect_refusal_as(other_table_player)
    end
  end

  describe "profile joueur" do
    it "follows allowed_roles for the joueur of the party (404 when gm_only, success otherwise)" do
      if allowed_roles == :gm_only
        expect_refusal_as(player)
      else
        expect_success_as(player)
      end
    end
  end

  describe "profile MJ" do
    it "succeeds for the MJ of the party" do
      expect_success_as(game_master)
    end
  end

  describe "profile ressource d'une autre partie" do
    it "gets 404 for a ressource d'une autre partie requested under the URL of an accessible party" do
      skip "other_party_resource_path is not provided" if other_party_resource_path.nil?

      path = other_party_resource_path.call(party, other_party)
      request_as(member_of_both_tables, path, refused: true)

      expect(response).to have_http_status(:not_found)
    end
  end
end
