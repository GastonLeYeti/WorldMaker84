# Saved creation of the sheet of the signed-in player in the party of the URL.
# The party is loaded through the PartyPolicy scope (404 outside the table, 403
# when closed, via PartyScoped); CharacterPolicy#create? reserves the action to
# the players of that party. The sheet is attached to the signed-in account and
# to that party, never to an identifier of the request. Only the choices (race,
# job, bonus skill) and the six points are read; the race and the job are
# searched in the universe of the party only. Derived values are not stored:
# the model validates the rules (6 points, universe, skill already acquired).
#
# The creation screen (steps 1 to 4: race, job, characteristics, bonus skill) is a GET form: the choices
# travel in the query, the preview is computed here by Rules::CharacterSheet
# and nothing is saved. Same access as the creation: the players of the table
# only; every other account gets the 404 of an unknown party.
class CharactersController < ApplicationController
  include PartyScoped

  STEPS = [ 1, 2, 3, 4 ].freeze

  # GET /parties/:party_id/characters/new?step&race_id&job_id&points[<characteristic>]
  def new
    authorize Character.new(party: party, user: current_user), :create?
    prepare_screen
  end

  # GET /parties/:party_id/character: the own sheet of the signed-in account in
  # this party, or { character: null } when there is none. Looked up through the
  # CharacterPolicy scope restricted to the current account: never an identifier
  # of the request, so no other sheet (not even the game master's view) is served.
  def show
    character = policy_scope(Character).includes(:race, :job, :bonus_skill)
                                       .find_by(party_id: party.id, user_id: current_user.id)
    authorize character, :show? if character
    render json: { character: OwnCharacterSheetProjection.call(character) }
  end

  # POST /parties/:party_id/characters
  def create
    character = Character.new(character_attributes.merge(party: party, user: current_user))
    authorize character

    saved = save(character)
    respond_to do |format|
      format.json { render_json_result(character, saved) }
      format.html { saved ? redirect_to(my_sheet_tab_path(party), status: :see_other) : render_refusal(character) }
    end
  end

  private

  # State of the screen from the query (or from the refused submission): the
  # chosen race, job and bonus skill (found in the universe of the party and
  # the global pool only), the validated points and the server-side preview.
  def prepare_screen
    @races = universe_templates(Race)
    @jobs = universe_templates(Job)
    @race = @races.find { |race| race.id.to_s == scalar_param(:race_id) }
    @job = @jobs.find { |job| job.id.to_s == scalar_param(:job_id) }
    @points = query_points
    @name = scalar_param(:name).to_s
    @step = reachable_step(scalar_param(:step).to_i)
    @skills = Skill.order(:name, :id).to_a
    @bonus_skill = chosen_bonus_skill
    @sheet = Rules::CharacterSheet.call(race: @race || Race.new, job: @job || Job.new, points: @points, bonus_skill: @bonus_skill)
    @game_master = game_master_projection
  end

  # The bonus skill of the query, unless the racial or the job skill already
  # carries its name: an unavailable skill is never selected.
  def chosen_bonus_skill
    skill = @skills.find { |candidate| candidate.id.to_s == scalar_param(:bonus_skill_id) }
    return if skill.nil? || @race.nil? || @job.nil?

    skill unless Rules::CharacterSheet.already_acquired?(skill.name, race: @race, job: @job)
  end

  def render_json_result(character, saved)
    if saved
      render json: present(character), status: :created
    else
      render json: { errors: character.errors.to_hash(true) }, status: :unprocessable_content
    end
  end

  # The screen again, with the choices kept and the refusal written in clear.
  def render_refusal(character)
    params[:step] = "4"
    prepare_screen
    @errors = character.errors.full_messages
    render :new, status: :unprocessable_content
  end

  # Races / jobs of the universe of the party only, so a record of another
  # universe is never listed, nor selectable through a forged identifier.
  def universe_templates(model)
    model.where(universe_id: party.universe_id).includes(:source_universe).order(:name, :id).to_a
  end

  # Requested step, clamped to the delivered steps and to the choices made:
  # step 2 needs a race, step 3 a race and a job, step 4 the six points spread.
  # A forged later step lands on the last reachable one.
  def reachable_step(requested)
    step = requested.clamp(STEPS.first, STEPS.last)
    step = 3 if step == 4 && @points.values.sum != Character::TOTAL_POINTS
    step = 2 if step == 3 && @job.nil?
    step = 1 if step == 2 && @race.nil?
    step
  end

  # The spread points of the query, for display only: whole numbers from 0 up,
  # keyed by characteristic, with no cap per characteristic. Only the total is
  # bounded by the budget. Anything else (negative, fractional, array, hash,
  # over budget in total) counts as nothing spread.
  def query_points
    raw = params[:points]
    spread = Rules::CharacterSheet::CHARACTERISTICS.index_with do |key|
      value = raw[key] if raw.respond_to?(:key?)
      value.is_a?(String) && value.match?(/\A\d+\z/) ? value.to_i : 0
    end
    spread.values.sum > Character::TOTAL_POINTS ? spread.transform_values { 0 } : spread
  end

  # A query value is read as a plain string only (never an array nor a hash).
  def scalar_param(key)
    value = params[key]
    value if value.is_a?(String)
  end

  # Public projection (pseudo, readable identifier) of the game master.
  def game_master_projection
    membership = PartyMembership.gm.where(party_id: party.id).includes(:user).first
    PublicAccountProjection.call(membership.user) if membership
  end

  def character_attributes
    { name: scalar_param(:name),
      race: Race.find_by(id: params[:race_id], universe_id: party.universe_id),
      job: Job.find_by(id: params[:job_id], universe_id: party.universe_id),
      bonus_skill: Skill.find_by(id: params[:bonus_skill_id]) }.merge(spread_points)
  end

  # Only the six known characteristics are read; the total is validated by the model.
  def spread_points
    raw = params[:points]
    return {} unless raw.respond_to?(:permit)

    Rules::CharacterSheet::CHARACTERISTICS.each_with_object({}) do |key, points|
      points[:"#{key}_points"] = raw[key] if raw.key?(key)
    end
  end

  # A concurrent double submission loses on the unique index: plain error.
  def save(character)
    character.save
  rescue ActiveRecord::RecordNotUnique
    character.errors.add(:user, :taken)
    false
  end

  def present(character)
    sheet = Rules::CharacterSheet.call(race: character.race, job: character.job, bonus_skill: character.bonus_skill,
                                       points: Rules::CharacterSheet::CHARACTERISTICS.index_with { |key| character[:"#{key}_points"] })
    { id: character.id,
      characteristics: sheet.characteristics.transform_values { |c| c.slice(:base, :race, :job, :points, :total, :modifier) },
      skills: sheet.skills.map { |skill| { name: skill[:name], origin: skill[:origin] } } }
  end
end
