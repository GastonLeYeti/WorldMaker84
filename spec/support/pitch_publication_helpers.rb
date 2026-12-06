# Helpers for the acceptance specs of the publication of the pitch by the game
# master (published version frozen and stored apart from the draft, publication
# again allowed, publication final, visibility computed by the server).
#
# Contract asked of the developer (the ticket leaves the storage free, columns
# on `parties` or a linked table; the specs need fixed names for the reading
# side):
# - the draft stays `parties.pitch` / `Party#pitch` (edited by the existing
#   `PATCH /parties/:party_id/pitch`);
# - `Party#published_pitch`: the text of the published version (String), nil
#   as long as the game master never published; `Party#pitch_published_at`:
#   the time of the last publication (UTC), nil when never published;
#   `Party#pitch_published?`: whether a published version exists. A party
#   created before the migration or created afterwards is unpublished. Should
#   the storage be columns of `parties`, their names contain "publi" (the specs
#   leave them out of the "untouched attributes");
# - action: `POST /parties/:party_id/pitch/publish`, no parameter used: it
#   copies the current draft as the published version and stamps the time of
#   the request. Mutation over HTTP with CSRF; the party is loaded through the
#   PartyPolicy scope (PartyScoped) and the action is authorized by PartyPolicy
#   for the game master of the very party only: 404 for a player of the party,
#   a stranger and a member of another party; a visitor is redirected to the
#   sign-in page (HTML) or gets 401 (JSON). Success: 2xx (JSON accepted) or a
#   redirect (HTML). It writes neither the draft, nor the status, the universe
#   or the Bible, and enqueues no job. Publishing again replaces the published
#   version with the current draft;
# - no route removes the published version (no DELETE on a pitch route, no
#   "unpublish" route); the draft update never writes the published version;
# - player side: `TableProjection.pitch(party)` returns nil when never
#   published, else a Hash whose keys are taken from `text` (required: the
#   published text) and `published_at` (optional), symbols or strings;
# - game master side: `GmProjection.pitch(party)` returns a Hash with
#   `draft` (the draft), `published_text` (nil when never published),
#   `published_at` (Time or ISO 8601 String, nil when never published) and
#   `state`, one of "never_published", "up_to_date" (published version equal to
#   the draft) and "draft_differs".
module PitchPublicationHelpers
  include ActiveSupport::Testing::TimeHelpers

  TABLE_PITCH_KEYS = %w[text published_at].freeze
  GM_PITCH_KEYS = %w[draft published_text published_at state].freeze

  def publish_path(party) = "/parties/#{party.id}/pitch/publish"

  # Sends the publication as the current session. +token+ nil: a fresh valid
  # token; :none: no token header at all.
  def post_pitch_publish(party, token: nil, json: true, params: {})
    token = page_csrf_token if token.nil?
    headers = {}
    headers["ACCEPT"] = "application/json" if json
    headers["X-CSRF-Token"] = token unless token == :none
    post publish_path(party), params: params, headers: headers
  end

  # The session-wide CSRF token of an anonymous visitor, read from the meta tag
  # of the sign-in page. The authenticity token of the sign-in form is bound to
  # that form (per-form tokens) and is never valid on another route.
  def anonymous_csrf_token
    get "/users/sign_in"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends +verb+ on +path+ as the signed-in account, with a valid token.
  def forged_request(verb, path, params: {})
    send(verb, path, params: params, headers: { "X-CSRF-Token" => page_csrf_token, "ACCEPT" => "application/json" })
  end

  def fresh(party) = Party.find(party.id)

  def published?(party) = fresh(party).pitch_published?

  # Every stored attribute of the party but its timestamp and the publication
  # attributes: the draft, the status, the universe and the Bible among them.
  def attributes_outside_publication(party)
    fresh(party).attributes.except("updated_at").reject { |name, _| name.include?("publi") }
  end

  def table_pitch(party) = stringify(TableProjection.pitch(fresh(party)))
  def gm_pitch(party) = stringify(GmProjection.pitch(fresh(party)))

  def stringify(value) = value.respond_to?(:deep_stringify_keys) ? value.deep_stringify_keys : value

  # +value+ (Time or String) read as a time.
  def as_time(value) = value.is_a?(String) ? Time.zone.parse(value) : value
end
