# Creation of a party. The screen (steps Univers, Joueurs, Calibrage) is a GET
# screen: the choices travel in the query from step to step and nothing is
# written before the validation of the last step, a POST handled by +create+.
#
# Every universe belongs to one party only: the universes offered are the
# official ones (their referential is copied into a universe of the new party)
# plus the blank universe. An existing universe of the account is never offered
# nor reused: a universe_id of the query that is not an official one (an
# account's universe, another account's universe, an unknown id) counts as no
# choice and is never echoed.
class PartiesController < ApplicationController
  STEPS = [ 1, 2, 3 ].freeze
  BLANK = "blank".freeze

  # A creation carrying a guest list tells which identifiers exist: limited per
  # account like the lookup of an identifier (AccountLookupsController), so
  # that it cannot be used to enumerate accounts. A creation without a list is
  # not counted.
  rate_limit to: DeviseRateLimited::LIMIT, within: DeviseRateLimited::PERIOD,
             by: -> { current_user&.id }, only: :create, if: :guest_list_submitted?, store: Rails.cache,
             name: "party-creation-invitees", scope: "party-creation-invitees",
             with: -> { render_rate_limited_creation }

  # GET /parties/new?step&universe_id&invitee_ids[]
  def new
    authorize Party, :create?
    @official = policy_scope(Universe).where(official: true).order(:name, :id).to_a
    @official_race_counts = Race.where(universe_id: @official.map(&:id)).group(:universe_id).count
    @choice = chosen(@official)
    @step = reachable_step(scalar_param(:step).to_i)
    prepare_guests
    prepare_calibration(Party.new, SecureRandom.uuid) if @step == STEPS.last
  end

  # POST /parties: writes the party "generating" and enqueues its generation.
  # The universe is resolved among the official universes of the policy scope:
  # any other id (another account's universe, a universe of the account, an
  # unknown id) is the same 404 and nothing is written.
  def create
    authorize Party, :create?
    source = starting_universe
    @party = PartyCreation.new(owner: current_user, source: source, attributes: creation_attributes).call
    return redirect_to(gm_party_tab_path(@party), status: :see_other) if @party.persisted?

    render_refused_creation(source)
  end

  private

  def starting_universe
    id = creation_params[:universe_id]
    return BLANK if id == BLANK

    policy_scope(Universe).where(official: true).find(id)
  end

  # Scalar entries of the creation only: the status is never read.
  def creation_params
    @creation_params ||= params.expect(party: [ :name, :universe_id, :size, :weapons_count, :creatures_count, :pitch,
                                                :weapons_all, :creatures_all, :creation_key, { invitee_ids: [] } ])
  end

  # The « Tout » switch of a section stands for the draw "all".
  def creation_attributes
    creation_params.to_h.symbolize_keys.tap do |attributes|
      attributes[:weapons_count] = PartyCreation::ALL if attributes.delete(:weapons_all) == "1"
      attributes[:creatures_count] = PartyCreation::ALL if attributes.delete(:creatures_all) == "1"
    end
  end

  # Back to the last step of the screen, the entries kept and each refusal
  # written next to its field.
  def render_refused_creation(source, status: :unprocessable_content)
    @official = policy_scope(Universe).where(official: true).order(:name, :id).to_a
    @official_race_counts = Race.where(universe_id: @official.map(&:id)).group(:universe_id).count
    @choice = source
    @step = STEPS.last
    @invitee_ids = Array(creation_params[:invitee_ids]).grep(String).first(PartyPreparedInvitee::MAX + 1)
    prepare_calibration(@party, creation_params[:creation_key])
    flash.now[:alert] = [ t("parties.new.calibration.refused"), *@party.errors.full_messages_for(:base) ].join(" ")
    render :new, status: status
  end

  def guest_list_submitted? = creation_params[:invitee_ids].present?

  # Too many creations with a guest list: same screen, nothing resolved.
  def render_rate_limited_creation
    @party = Party.new
    @party.errors.add(:base, t("parties.prepared_invitees.errors.rate_limited"))
    render_refused_creation(starting_universe, status: :too_many_requests)
  end

  # Guest list carried in the address from step to step: only the people this
  # session has looked up (LookedUpAccounts), never the game master, 10 at most.
  # Any other value of the query is dropped and never echoed.
  def prepare_guests
    ids = params[:invitee_ids].is_a?(Array) ? params[:invitee_ids].grep(String) : []
    accounts = LookedUpAccounts.new(session).accounts(ids) - [ current_user ]
    @guests = PublicAccountProjection.call(accounts.first(PartyPreparedInvitee::MAX))
    @invitee_ids = @guests.pluck(:readable_id)
  end

  # Entries of the step « Calibrage »: the party being created (defaults or the
  # refused entries) and the key of the form.
  def prepare_calibration(draft, creation_key)
    @draft = draft
    @entries = params[:party].is_a?(ActionController::Parameters) ? creation_params : {}
    @creation_key = creation_key.to_s.presence || SecureRandom.uuid
  end

  # The chosen universe (an official record) or BLANK; nil when the
  # query holds nothing valid.
  def chosen(universes)
    value = scalar_param(:universe_id)
    return BLANK if value == BLANK

    universes.find { |universe| universe.id.to_s == value }
  end

  # Requested step clamped to the delivered steps; every step after the first
  # needs a valid universe choice, so a forged later step lands on step 1.
  def reachable_step(requested)
    step = requested.clamp(STEPS.first, STEPS.last)
    @choice.nil? ? STEPS.first : step
  end

  # A query value is read as a plain string only (never an array nor a hash).
  def scalar_param(key)
    value = params[key]
    value if value.is_a?(String)
  end
end
