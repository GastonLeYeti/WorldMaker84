# Screen of the creation of a party (steps Univers, Joueurs, Calibrage). It is
# a GET screen: the choices travel in the query from step to step and nothing
# is written before the validation of the last step.
#
# The universes offered come from the UniversePolicy scope only (the ones of
# the signed-in account and the official ones), plus the blank universe. A
# universe_id of the query that is not among them (another account's universe,
# an unknown id) counts as no choice and is never echoed.
class PartiesController < ApplicationController
  STEPS = [ 1, 2, 3 ].freeze
  BLANK = "blank".freeze

  # GET /parties/new?step&universe_id
  def new
    authorize Party, :create?
    universes = policy_scope(Universe).order(:name, :id).to_a
    @own, @official = universes.partition { |universe| !universe.official? }
    @counts = content_counts(@own)
    @official_race_counts = Race.where(universe_id: @official.map(&:id)).group(:universe_id).count
    @choice = chosen(universes)
    @step = reachable_step(scalar_param(:step).to_i)
  end

  private

  # The chosen universe (a record offered to the account) or BLANK; nil when the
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

  # { universe id => { races:, jobs:, armories: } } for the own universes.
  def content_counts(universes)
    ids = universes.map(&:id)
    races = Race.where(universe_id: ids).group(:universe_id).count
    jobs = Job.where(universe_id: ids).group(:universe_id).count
    armories = Armory.where(universe_id: ids).group(:universe_id).count
    ids.index_with { |id| { races: races.fetch(id, 0), jobs: jobs.fetch(id, 0), armories: armories.fetch(id, 0) } }
  end

  # A query value is read as a plain string only (never an array nor a hash).
  def scalar_param(key)
    value = params[key]
    value if value.is_a?(String)
  end
end
