# Screen of the creation of a party (steps Univers, Joueurs, Calibrage). It is
# a GET screen: the choices travel in the query from step to step and nothing
# is written before the validation of the last step.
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

  # GET /parties/new?step&universe_id
  def new
    authorize Party, :create?
    @official = policy_scope(Universe).where(official: true).order(:name, :id).to_a
    @official_race_counts = Race.where(universe_id: @official.map(&:id)).group(:universe_id).count
    @choice = chosen(@official)
    @step = reachable_step(scalar_param(:step).to_i)
  end

  private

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
