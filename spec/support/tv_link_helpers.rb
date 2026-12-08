# Helpers shared by the TV mode link specs.
#
# Contract asked of the developer (stated in the ticket comment). Models and
# classes are only referenced inside methods, so that an absent feature makes
# the examples fail instead of breaking the suite load.
#
# Management routes, reserved to the game master of the party, in JSON
# (`Accept` and `Content-Type: application/json`), with CSRF and Pundit:
#   POST   /parties/:party_id/tv_link             open  -> success, JSON { "url": "...", "expires_at": ISO 8601 }
#   POST   /parties/:party_id/tv_link/regenerate  replace -> success, same JSON
#   POST   /parties/:party_id/tv_link/extend      +6 h  -> success, JSON { "expires_at": ISO 8601 }
#   DELETE /parties/:party_id/tv_link             cut   -> success
# The "url" ends with `/tv/<date>-<party-name-slug>-<secret>`; the secret is
# alphanumeric ([A-Za-z0-9], at least 32 characters), so the last "-" splits it.
#
# Public page: GET /tv/:slug, without account.
#
# Storage: model `TvLink` (table tv_links) with party_id, secret_digest,
# expires_at and revoked_at (NULL = not revoked); one row with revoked_at NULL
# per party at most, enforced by the database.
#
# Real time: `TvChannel` (< ApplicationCable::Channel), subscription param
# `party_id`. `ApplicationCable::Connection` is identified by `current_user`
# and `tv_link`; a screen connects with the query parameter `tv_secret`.
# The game master subscribes to the same channel through its Devise session.
# Closing the subscriptions of a screen = disconnecting the remote
# connection(s) identified by that `tv_link`
# (`ActionCable.server.remote_connections.where(tv_link: link).disconnect`).
# End-of-mode signal: broadcast JSON `{ "event": "tv_ending_soon" }` on the
# stream of each subscriber; the game master's message also carries
# `"extendable": true`, the screen's message never does. Jobs run on Active Job.
module TvLinkHelpers
  include ActiveSupport::Testing::TimeHelpers

  JSON_HEADERS = { "ACCEPT" => "application/json", "CONTENT_TYPE" => "application/json" }.freeze
  PARTY_NAME = "Les Brumes d'Ys".freeze
  VARIABLE_HEADERS = %w[x-request-id x-runtime set-cookie date etag server-timing].freeze

  # Signs +user+ in through the real form on the integration session +session+.
  def login(session, user)
    session.get "/users/sign_in"
    token = session.response.body[/name="authenticity_token" value="([^"]+)"/, 1]
    session.post "/users/sign_in", params: { authenticity_token: token, user: { email: user.email, password: valid_password } }
  end

  # CSRF token of the session carried by +session+, read from the meta tag of a
  # page rendered with the layout: the sign-in page for a visitor, the account
  # page once signed in (Devise redirects a signed-in user away from sign-in).
  def meta_csrf_token(session)
    session.get "/users/sign_in"
    session.get "/users/edit" if session.response.redirect?
    session.response.body[/csrf-token" content="([^"]+)"/, 1]
  end

  # Sends a JSON request on +session+, with an optional CSRF token header.
  def api(session, verb, path, token: nil)
    headers = token ? JSON_HEADERS.merge("X-CSRF-Token" => token) : JSON_HEADERS
    session.public_send(verb, path, headers: headers)
    session.response
  end

  def link_path(party) = "/parties/#{party.id}/tv_link"

  # Opens a link as the game master on a fresh session; returns the JSON body.
  def open_link(party, gm)
    session = open_session
    login(session, gm)
    response = api(session, :post, link_path(party))
    expect(response).to be_successful, "open link refused: #{response.status} #{response.body}"
    JSON.parse(response.body)
  end

  def url_path(url) = URI.parse(url).path

  # "/tv/<date>-<name>-<secret>" -> "<date>-<name>-<secret>"
  def slug_of(url) = url_path(url).delete_prefix("/tv/")

  def secret_of(url) = slug_of(url).rpartition("-").last

  def tv_path(slug) = "/tv/#{slug}"

  # Same secret, other decorative part.
  def decorated(secret, date: "2020-01-01", name: "autre-nom") = "#{date}-#{name}-#{secret}"

  def random_secret = SecureRandom.alphanumeric(40)

  # Fetches the public page on a fresh anonymous session.
  def tv_get(slug)
    session = open_session
    session.get tv_path(slug)
    session.response
  end

  def comparable_headers(response)
    headers = response.headers.to_h.transform_keys(&:downcase).except(*VARIABLE_HEADERS)
    headers.transform_values { |value| value.is_a?(String) ? value.gsub(/'nonce-[^']+'/, "'nonce-NONCE'") : value }
  end

  # Response body without the per-request CSP nonce (attributes and meta tag).
  def comparable_body(response)
    response.body.gsub(/nonce="[^"]*"/, 'nonce="NONCE"').gsub(/(name="csp-nonce" content=")[^"]+/, '\1NONCE')
  end

  def link_state(party)
    TvLink.where(party_id: party.id).order(:id).pluck(:id, :secret_digest, :expires_at, :revoked_at)
  end

  def active_links(party) = TvLink.where(party_id: party.id, revoked_at: nil)

  # Runs the Active Job adapter of the test: queued jobs are kept (with their
  # scheduled time) instead of being executed.
  def use_test_queue_adapter
    @previous_queue_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
  end

  def restore_queue_adapter
    ActiveJob::Base.queue_adapter = @previous_queue_adapter
  end

  # Executes the jobs whose scheduled time is reached, once each. Stale jobs
  # (superseded by a prolongation, a regeneration or a cut) must be harmless.
  def run_due_jobs
    @executed_job_ids ||= []
    loop do
      due = ActiveJob::Base.queue_adapter.enqueued_jobs.select do |entry|
        !@executed_job_ids.include?(entry["job_id"]) && (entry[:at].nil? || Time.zone.at(entry[:at]) <= Time.current)
      end
      break if due.empty?

      due.each do |entry|
        @executed_job_ids << entry["job_id"]
        ActiveJob::Base.execute(entry.select { |key, _| key.is_a?(String) })
      end
    end
  end

  # Decoded messages broadcast on +stream+.
  def messages_on(stream)
    ActionCable.server.pubsub.broadcasts(stream).map { |raw| JSON.parse(raw) }
  end

  # True when the connections identified by +link+ were told to disconnect.
  def disconnected?(link)
    pubsub = ActionCable.server.pubsub
    pubsub.instance_variable_get(:@channels_data).keys.any? do |channel|
      channel.to_s.start_with?("action_cable/") && channel.to_s.include?(link.to_gid_param) &&
        pubsub.broadcasts(channel).any? { |raw| JSON.parse(raw)["type"] == "disconnect" }
    end
  end
end
