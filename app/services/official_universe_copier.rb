# Copies an official universe (races, jobs, armory with its restrictions) into a
# new universe owned by a game master. The copy holds new records only, so the
# official seed is never shared nor written. Everything runs in one transaction:
# a failure leaves no partial universe behind. Creatures join the copy with the
# Creatures epic.
class OfficialUniverseCopier
  # Returns the new Universe. Raises ActiveRecord::RecordNotFound when
  # +universe_id+ is not an official universe.
  def self.call(universe_id:, owner:) = new(universe_id:, owner:).call

  def initialize(universe_id:, owner:)
    @source = Universe.where(official: true).find(universe_id)
    @owner = owner
  end

  def call
    Universe.transaction do
      @copy = Universe.create!(name: @source.name, owner: @owner, official: false)
      @races = copy_referential(@source.races)
      @jobs = copy_referential(@source.jobs)
      @source.armories.includes(:armory_races, :armory_jobs).order(:id).each { |armory| copy_armory(armory) }
      @copy
    end
  end

  private

  # Copies races or jobs; returns a hash from source id to copied record.
  def copy_referential(scope)
    scope.order(:id).index_by(&:id).transform_values { |record| duplicate(record) }
  end

  # The restriction lists are assigned before saving: the model requires a
  # non-empty list whenever a restriction is not "all".
  def copy_armory(armory)
    copied = build(armory)
    copied.allowed_races = armory.armory_races.map { |link| @races.fetch(link.race_id) }
    copied.allowed_jobs = armory.armory_jobs.map { |link| @jobs.fetch(link.job_id) }
    copied.save!
  end

  # New record in the copy with the same business values, remembering its origin.
  def build(record)
    attributes = record.attributes.except("id", "created_at", "updated_at")
    record.class.new(attributes.merge("universe_id" => @copy.id, "source_universe_id" => @source.id))
  end

  def duplicate(record) = build(record).tap(&:save!)
end
