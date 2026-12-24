# Loads a folder seeds/<slug>/ (universe.json, races.json, jobs.json,
# weapons.json, creatures.json) into an official Universe and its referential.
# It is the only write path of official universes: the Universe is created once
# (read only afterwards) and found again by its name, every other element is
# found again by name within the universe and updated in place. Everything runs
# in one transaction; an invalid folder raises InvalidSeed naming the file and
# the faulty entry, and nothing is written.
class UniverseSeedLoader
  # Raised for any invalid folder, file or entry.
  class InvalidSeed < StandardError; end

  DEFAULT_AREA = { area_shape: "circle", area_size: 1 }.freeze
  FILES = %w[universe.json races.json jobs.json weapons.json creatures.json].freeze
  MODIFIER_KEYS = %w[strength dexterity constitution intelligence wisdom charisma].freeze
  # An armor protects and deals no damage: it carries none of these keys.
  ATTACK_KEYS = %w[range_type damage range area_shape area_size].freeze

  # Loads one folder and returns the official Universe.
  def self.load!(folder) = new(folder).load!

  # Loads every direct subfolder of +root+ holding a universe.json.
  def self.load_all!(root = Rails.root.join("seeds"))
    Dir.glob(File.join(root.to_s, "*", "universe.json")).sort.map { |file| load!(File.dirname(file)) }
  end

  def initialize(folder)
    @folder = Pathname(folder)
  end

  def load!
    data = FILES.index_with { |file| read(file) }
    ActiveRecord::Base.transaction do
      universe = find_or_create_universe(data.fetch("universe.json"))
      races = import_templates("races.json", data, universe, Race)
      jobs = import_templates("jobs.json", data, universe, Job)
      import_weapons(data.fetch("weapons.json"), universe, races, jobs)
      import_creatures(data.fetch("creatures.json"), universe)
      universe
    end
  end

  private

  # Reads and parses +file+, failing with the file name when absent or malformed.
  def read(file)
    path = @folder.join(file)
    raise InvalidSeed, "#{file}: file not found in #{@folder}" unless path.file?

    JSON.parse(path.read)
  rescue JSON::ParserError => e
    raise InvalidSeed, "#{file}: invalid JSON (#{e.message.lines.first.strip})"
  end

  # The universe is found by name among official ones; it is never updated.
  def find_or_create_universe(entry)
    name = entry.is_a?(Hash) ? entry["name"].to_s.strip : ""
    raise InvalidSeed, "universe.json: name is missing" if name.empty?

    Universe.find_by(name: name, official: true) || save!("universe.json", name, Universe.new(name: name, official: true))
  end

  # Imports races or jobs; returns the records indexed by name.
  def import_templates(file, data, universe, model)
    entries(file, data.fetch(file)).to_h do |entry|
      record = model.find_or_initialize_by(universe: universe, name: entry["name"])
      record.assign_attributes(template_attributes(file, entry, model))
      [ entry["name"], save!(file, entry["name"], record) ]
    end
  end

  def template_attributes(file, entry, model)
    attributes = { own_skill: entry["skill"] }
    attributes[:hit_die] = entry["hit_die"] if model == Job
    attributes.merge(modifier_attributes(file, entry))
  end

  # Maps "modifiers" onto the six *_modifier columns (missing ones: 0).
  def modifier_attributes(file, entry)
    modifiers = entry["modifiers"]
    fail_entry(file, entry, "modifiers must be an object") unless modifiers.is_a?(Hash)
    unknown = modifiers.keys - MODIFIER_KEYS
    fail_entry(file, entry, "modifier outside the 6 characteristics: #{unknown.join(', ')}") if unknown.any?
    fail_entry(file, entry, "modifiers must be integers") unless modifiers.values.all?(Integer)

    MODIFIER_KEYS.to_h { |key| [ :"#{key}_modifier", modifiers.fetch(key, 0) ] }
  end

  def import_weapons(list, universe, races, jobs)
    entries("weapons.json", list).each do |entry|
      weapon = Armory.find_or_initialize_by(universe: universe, name: entry["name"])
      weapon.assign_attributes(weapon_attributes(entry))
      assign_restriction("weapons.json", entry, weapon, "allowed_races", races)
      assign_restriction("weapons.json", entry, weapon, "allowed_jobs", jobs)
      save!("weapons.json", entry["name"], weapon)
    end
  end

  def weapon_attributes(entry)
    {
      kind: entry["kind"], range_type: entry["range_type"], damage: entry["damage"], range: entry["range"],
      rarity: optional_rarity("weapons.json", entry), **area_attributes(entry), **category_attributes(entry)
    }
  end

  # An entry without category is a weapon, of armor value 0 unless given.
  def category_attributes(entry)
    return armor_attributes(entry) if entry["category"] == "armor"

    { category: entry["category"] || "weapon", armor_value: entry["armor_value"] || 0 }
  end

  # The armor value is required. The kind may be left out: "melee" is then
  # stored, the only kind that goes without a range type.
  def armor_attributes(entry)
    attack_keys = ATTACK_KEYS.reject { |key| entry[key].nil? }
    fail_entry("weapons.json", entry, "an armor has no #{attack_keys.join(', ')}") if attack_keys.any?

    { category: "armor", armor_value: entry["armor_value"], kind: entry["kind"] || "melee" }
  end

  # Shape and size are optional: an area weapon without them is a circle of radius 1.
  def area_attributes(entry)
    shaped = entry["range_type"] == "area" && !entry.key?("area_shape") && !entry.key?("area_size")
    return DEFAULT_AREA if shaped

    { area_shape: entry["area_shape"], area_size: entry["area_size"] }
  end

  # "all" sets the flag and clears the list; a list must only cite known names.
  def assign_restriction(file, entry, weapon, key, available)
    value = entry[key]
    flag = key.delete_prefix("allowed_")
    if value == "all"
      weapon.public_send(:"all_#{flag}=", true)
      weapon.public_send(:"#{key}=", [])
    elsif value.is_a?(Array) && value.any?
      unknown = value - available.keys
      fail_entry(file, entry, "#{key} cites unknown #{flag.singularize}(s): #{unknown.join(', ')}") if unknown.any?
      weapon.public_send(:"all_#{flag}=", false)
      weapon.public_send(:"#{key}=", available.values_at(*value.uniq))
    else
      fail_entry(file, entry, "#{key} must be \"all\" or a non-empty list of names")
    end
  end

  def import_creatures(list, universe)
    entries("creatures.json", list).each do |entry|
      creature = Creature.find_or_initialize_by(universe: universe, name: entry["name"])
      creature.assign_attributes(creature_attributes(entry))
      save!("creatures.json", entry["name"], creature)
    end
  end

  def creature_attributes(entry)
    abilities = entry["abilities"]
    fail_entry("creatures.json", entry, "abilities must be an object") unless abilities.is_a?(Hash)
    unknown = abilities.keys - MODIFIER_KEYS
    fail_entry("creatures.json", entry, "unknown abilities: #{unknown.join(', ')}") if unknown.any?
    rarity = Rarity.from_label(entry["rarity"])
    fail_entry("creatures.json", entry, "unknown or missing rarity: #{entry['rarity'].inspect}") if rarity.nil?

    abilities.symbolize_keys.merge(
      hit_points: entry["hp"], behavior: entry["behavior"], description: entry["description"], rarity: rarity
    )
  end

  # A weapon rarity is optional; when given it must be a known French label.
  def optional_rarity(file, entry)
    return nil if entry["rarity"].nil?

    Rarity.from_label(entry["rarity"]) || fail_entry(file, entry, "unknown rarity: #{entry['rarity'].inspect}")
  end

  # Checks a file holds an array of objects with distinct, non-blank names.
  def entries(file, list)
    raise InvalidSeed, "#{file}: an array of entries is expected" unless list.is_a?(Array) && list.all?(Hash)

    names = list.map { |entry| entry["name"].to_s.strip }
    raise InvalidSeed, "#{file}: an entry has no name" if names.any?(&:empty?)

    duplicate = names.tally.find { |_, count| count > 1 }&.first
    raise InvalidSeed, "#{file}: duplicate entry #{duplicate}" if duplicate

    list
  end

  def save!(file, name, record)
    record.save!
    record
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved, ActiveRecord::StatementInvalid => e
    raise InvalidSeed, "#{file}: #{name}: #{e.message}"
  end

  def fail_entry(file, entry, message)
    raise InvalidSeed, "#{file}: #{entry['name']}: #{message}"
  end
end
