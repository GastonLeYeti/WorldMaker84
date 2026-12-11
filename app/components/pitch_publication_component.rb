# Publication block of the pitch in the game master's party tab: the state the
# players see (never published, up to date, draft modified since), the date of
# the publication, and the single control that publishes or republishes. The
# server decides everything (rights, state, what is published); the control
# only posts the form to the publication action after an inline confirmation,
# the publication being final. There is no control to make the pitch private.
class PitchPublicationComponent < ViewComponent::Base
  include Rails.application.routes.url_helpers

  STATES = {
    "never_published" => { tone: :neutral, action: :publish },
    "up_to_date" => { tone: :success, action: nil },
    "draft_differs" => { tone: :accent, action: :republish }
  }.freeze

  DATE_FORMAT = "%-d %B %Y à %H:%M (UTC)".freeze

  # `pitch` is GmProjection.pitch(party); `publishable` says whether the
  # policy lets the viewer publish (the control is left out otherwise).
  def initialize(party:, pitch:, publishable: true)
    @party = party
    @pitch = pitch
    @publishable = publishable
    super()
  end

  attr_reader :party

  def state = @pitch.fetch(:state)

  def tone = STATES.fetch(state).fetch(:tone)

  # :publish, :republish or nil when no control is offered.
  def action
    STATES.fetch(state).fetch(:action) if @publishable
  end

  def published_at
    Time.iso8601(@pitch[:published_at]) if @pitch[:published_at]
  end

  def formatted_date = I18n.l(published_at.utc, format: DATE_FORMAT)

  def refresh_path = gm_party_tab_path(party)
end
