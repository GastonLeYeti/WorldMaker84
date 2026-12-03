# Helpers for the "Séance : le MJ propose, modifie et supprime une séance"
# specs (server side of the proposal, the update and the deletion, with the
# e-mails sent to the players).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - routes, JSON requests (Accept: application/json), CSRF and Pundit, the party
#   loaded through PartyScoped (404 for a party the user does not belong to):
#   `POST   /parties/:party_id/game_sessions`
#   `PATCH  /parties/:party_id/game_sessions/:id`
#   `DELETE /parties/:party_id/game_sessions/:id`
#   Success: any 2xx. Refusal for a business reason: 422 with a message in the
#   body, taken from config/locales/fr.yml (the validation messages of the model).
# - permitted parameters, under `game_session`: `starts_at` (ISO 8601 with an
#   offset, stored in UTC), `duration_minutes`, `location` (online / at_gm_home /
#   other), `location_details`, `message`, `follow_up_enabled` (boolean: the
#   reminder sent to the players who have not answered 48 h before the session;
#   column of game_sessions, true by default). The party comes from the URL and
#   the author is the signed-in game master: `party_id`, `author_id` and
#   `proposed_by_id` are never read from the parameters.
# - e-mails: sent with `deliver_later` (nothing is delivered inside the request;
#   the delivery is an ActionMailer::MailDeliveryJob in the queue) to every player
#   of the party (never to the game master) whose "sessions" notification
#   category is not turned off, on a proposal and when the start (date or hour)
#   of a session changes; nothing is sent on a deletion nor on any other change.
#   The message is read in ActionMailer::Base.deliveries (delivery method :test).
#   Its answer links are `/seances/reponse/<token>` anchors, issued with
#   GameSessionResponseToken.issue, labelled "Je serai là" and "Je ne peux pas".
# - changing the start of a session removes every answer (back to "sans réponse").
module GameSessionProposalHelpers
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  LINK_PATTERN = %r{/seances/reponse/([A-Za-z0-9_-]{43})}

  def now = Time.utc(2026, 10, 20, 12, 0)
  def collection_path(party) = "/parties/#{party.id}/game_sessions"
  def member_path(game_session, party = game_session.party) = "#{collection_path(party)}/#{game_session.id}"

  def proposal(**overrides)
    { game_session: { starts_at: "2026-11-07T19:00:00+01:00", duration_minutes: 180, location: "online",
                      message: "Retrouvons-nous" }.merge(overrides) }
  end

  # Party with its game master and `players` players: [party, gm (User), players (PartyMembership)].
  def build_table(players: 3)
    party = create(:party)
    gm = create(:user)
    create(:party_membership, :game_master, party: party, user: gm)
    [ party, gm, Array.new(players) { create(:party_membership, :player, party: party) } ]
  end

  def new_session(party, gm, **attributes)
    GameSession.create!({ party: party, author: gm, starts_at: Time.utc(2026, 11, 7, 18, 0), duration_minutes: 180,
                          location: "online" }.merge(attributes))
  end

  def csrf_meta_token = response.body[/name="csrf-token" content="([^"]+)"/, 1]

  def login(user)
    get "/users/sign_in"
    post "/users/sign_in", params: { authenticity_token: response.body[/name="authenticity_token" value="([^"]+)"/, 1],
                                     user: { email: user.email, password: "correct horse battery staple" } }
  end

  def page_token
    get "/users/edit"
    csrf_meta_token
  end

  # JSON mutation with the CSRF token of the page (token: nil sends none).
  def send_json(verb, path, params: {}, token: page_token)
    headers = { "ACCEPT" => "application/json" }
    headers["X-CSRF-Token"] = token if token
    public_send(verb, path, params: params, headers: headers)
  end

  def snapshot
    [ GameSession.order(:id).pluck(:id, :party_id, :author_id, :starts_at, :location, :message),
      GameSessionAttendance.order(:id).pluck(:game_session_id, :party_membership_id, :status),
      GameSessionResponseToken.count ]
  end

  def deliveries = ActionMailer::Base.deliveries
  def mail_jobs = enqueued_jobs.select { |job| job["job_class"] == "ActionMailer::MailDeliveryJob" }
  def recipients = deliveries.flat_map(&:to)
  def body_of(mail) = (mail.html_part || mail).body.decoded
  def text_of(mail) = (mail.text_part || mail).body.decoded
  def tokens_of(mail) = body_of(mail).scan(LINK_PATTERN).flatten.uniq

  def usable_status(token) = GameSessionResponseToken.find_usable(token)&.status
  def answer_of(game_session, membership) = game_session.reload.response_status_of(membership)
end
