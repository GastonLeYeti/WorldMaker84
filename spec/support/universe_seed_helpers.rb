require "json"
require "tmpdir"

# Helpers for the specs of the universe seed loader (Trello ajIkHmJO). The
# reference folder spec/fixtures/seeds/monde-d-essai/ mirrors the draft format
# (universe.json, races.json, jobs.json, weapons.json, creatures.json); each
# invalid case is a temporary copy of it with one entry altered, so the
# reference folder itself is never modified.
module UniverseSeedHelpers
  SEED_FIXTURE = Rails.root.join("spec/fixtures/seeds/monde-d-essai")

  # The loader under test, resolved lazily so a missing class fails the
  # example, not the loading of the suite.
  def seed_loader = "UniverseSeedLoader".constantize

  # Error class raised by the loader for an invalid folder.
  def invalid_seed_error = "UniverseSeedLoader::InvalidSeed".constantize

  # Copies the reference folder into a fresh temporary directory (optionally
  # under +root+, named +slug+), yields a mutator to alter its JSON files and
  # returns the copied folder.
  def seed_copy(root: Dir.mktmpdir("universe-seed"), slug: "monde-d-essai")
    (@seed_copy_roots ||= []) << root
    folder = Pathname(root).join(slug)
    FileUtils.mkdir_p(folder)
    FileUtils.cp(Dir[SEED_FIXTURE.join("*.json").to_s], folder)
    yield SeedFolder.new(folder) if block_given?
    folder
  end

  # Row counts of every table the loader may write to.
  def referential_counts
    {
      universes: Universe.count, races: Race.count, jobs: Job.count, armories: Armory.count,
      armory_races: ArmoryRace.count, armory_jobs: ArmoryJob.count, creatures: Creature.count,
      skills: Skill.count
    }
  end

  # Read and rewrite access to the JSON files of a copied seed folder.
  class SeedFolder
    def initialize(folder)
      @folder = folder
    end

    # Yields the parsed content of +file+ and writes it back.
    def edit(file)
      path = @folder.join(file)
      data = JSON.parse(path.read)
      yield data
      path.write(JSON.pretty_generate(data))
    end

    # Yields the entry named +name+ of the array file +file+.
    def edit_entry(file, name)
      edit(file) do |entries|
        entry = entries.find { |candidate| candidate["name"] == name }
        raise ArgumentError, "no entry #{name} in #{file}" if entry.nil?

        yield entry
      end
    end
  end
end

RSpec.configure do |config|
  config.include UniverseSeedHelpers, :universe_seed
  config.after(:each, :universe_seed) do
    Array(@seed_copy_roots).each { |root| FileUtils.rm_rf(root) }
  end
end
