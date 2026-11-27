require "rails_helper"

# Acceptance (Trello ajIkHmJO "Chargeur de seeds JSON : importer
# seeds/<univers>/ en univers officiel, idempotent et en lecture seule").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - `UniverseSeedLoader.load!(folder)` loads one folder seeds/<slug>/
#   (String or Pathname) into an official Universe (official: true, no owner)
#   and returns it. The universe is found again by its `name` (no slug column,
#   no migration in this ticket), so a second run creates nothing new; races,
#   jobs, weapons and creatures are found again by name within the universe and
#   updated in place.
# - Everything runs in one transaction: any invalid entry raises
#   `UniverseSeedLoader::InvalidSeed` (a StandardError) whose message names
#   the file (e.g. "races.json") and the faulty entry, and nothing is written.
# - `UniverseSeedLoader.load_all!(root = Rails.root.join("seeds"))` loads every
#   direct subfolder of root holding a universe.json; db/seeds.rb calls it.
# - Mapping of the draft format (keys in English, contents in French):
#   race / job `modifiers` -> `<characteristic>_modifier` (missing ones: 0),
#   `skill` -> `own_skill`, job `hit_die` -> `hit_die`; weapon `kind`,
#   `range_type`, `damage`, `range`, `rarity` (French label converted by
#   Rarity.from_label), `allowed_races` / `allowed_jobs` ("all" or a list of
#   names of the same universe) -> `all_races` / `all_jobs` and the
#   `allowed_races` / `allowed_jobs` collections; creature `abilities` -> the
#   six characteristics, `hp` -> `hit_points`, `behavior`, `rarity` (French
#   label), `description`. Other keys (reference, pitch, counts...) are ignored.
RSpec.describe "UniverseSeedLoader", :universe_seed, type: :model do
  def official_universe = Universe.find_by!(name: "Monde d'essai")

  # Expects the loader to refuse +folder+ with a message naming every fragment.
  def expect_refused(folder, *fragments)
    expect { seed_loader.load!(folder) }.to raise_error(invalid_seed_error) { |error|
      expect(error.message).to include(*fragments)
    }
  end

  describe "criterion 1: given a folder where a race or job modifier targets a key outside the 6 characteristics, " \
           "when the loader runs" do
    it "fails naming races.json and the race, and writes nothing (transaction)" do
      before = referential_counts
      folder = seed_copy { |seed| seed.edit_entry("races.json", "Taupin") { |race| race["modifiers"]["stealth"] = 1 } }

      expect_refused(folder, "races.json", "Taupin")
      expect(referential_counts).to eq(before)
    end

    it "fails naming jobs.json and the job when a job modifier targets a skill of the pool, and writes nothing" do
      before = referential_counts
      folder = seed_copy { |seed| seed.edit_entry("jobs.json", "Mineur") { |job| job["modifiers"]["Discrétion"] = 1 } }

      expect_refused(folder, "jobs.json", "Mineur")
      expect(referential_counts).to eq(before)
    end

    it "leaves an already loaded official universe unchanged when the new version of the folder is invalid" do
      seed_loader.load!(seed_copy)
      before = referential_counts
      race_before = Race.find_by!(name: "Humain").attributes
      folder = seed_copy do |seed|
        seed.edit_entry("races.json", "Humain") { |race| race["skill"] = "Changed." }
        seed.edit_entry("races.json", "Taupin") { |race| race["modifiers"]["perception"] = 2 }
      end

      expect_refused(folder, "races.json", "Taupin")
      expect(referential_counts).to eq(before)
      expect(Race.find_by!(name: "Humain").attributes).to eq(race_before)
    end
  end

  describe "criterion 2: given a weapon whose allowed_races or allowed_jobs cites a race or job missing from the " \
           "same universe, when the loader runs" do
    it "fails naming the weapon and the unknown race, without writing anything" do
      before = referential_counts
      folder = seed_copy do |seed|
        seed.edit_entry("weapons.json", "Revolver de poche") { |weapon| weapon["allowed_races"] = %w[Humain Elfe] }
      end

      expect_refused(folder, "weapons.json", "Revolver de poche", "Elfe")
      expect(referential_counts).to eq(before)
    end

    it "fails naming the weapon and the unknown job, without writing anything" do
      before = referential_counts
      folder = seed_copy do |seed|
        seed.edit_entry("weapons.json", "Bâton de dynamite") { |weapon| weapon["allowed_jobs"] = [ "Artificier" ] }
      end

      expect_refused(folder, "weapons.json", "Bâton de dynamite", "Artificier")
      expect(referential_counts).to eq(before)
    end

    it "refuses a race that only exists in another official universe" do
      other = seed_copy(slug: "autre-monde") do |seed|
        seed.edit("universe.json") { |universe| universe["name"] = "Autre monde" }
        seed.edit_entry("races.json", "Taupin") { |race| race["name"] = "Nain" }
      end
      seed_loader.load!(other)
      before = referential_counts
      folder = seed_copy do |seed|
        seed.edit_entry("weapons.json", "Revolver de poche") { |weapon| weapon["allowed_races"] = %w[Humain Nain] }
      end

      expect_refused(folder, "weapons.json", "Revolver de poche", "Nain")
      expect(referential_counts).to eq(before)
      expect(Universe.where(name: "Monde d'essai")).to be_empty
    end
  end

  describe "criterion 4: given the valid fixture (2 races, 2 jobs, 3 weapons, 2 creatures), when the loader runs " \
           "twice in a row" do
    before do
      2.times { seed_loader.load!(seed_copy) }
    end

    it "keeps a single official universe without owner, with exactly these numbers of elements" do
      expect(Universe.where(official: true).count).to eq(1)
      universe = official_universe
      expect(universe).to have_attributes(official: true, owner_id: nil)
      expect(Race.where(universe: universe).pluck(:name)).to contain_exactly("Humain", "Taupin")
      expect(Job.where(universe: universe).pluck(:name)).to contain_exactly("Pistolero", "Mineur")
      expect(Armory.where(universe: universe).pluck(:name))
        .to contain_exactly("Couteau de poche", "Revolver de poche", "Bâton de dynamite")
      expect(Creature.where(universe: universe).pluck(:name)).to contain_exactly("Coyote famélique", "Wendigo des mesas")
    end

    it "duplicates no restriction row" do
      expect(ArmoryRace.count).to eq(1)
      expect(ArmoryJob.count).to eq(2)
    end

    it "returns the official universe" do
      expect(seed_loader.load!(seed_copy)).to eq(official_universe)
    end

    it "updates an element in place when the folder changes, without duplicating it" do
      human_id = Race.find_by!(name: "Humain").id
      folder = seed_copy { |seed| seed.edit_entry("races.json", "Humain") { |race| race["skill"] = "Nouvelle capacité." } }

      seed_loader.load!(folder)

      expect(Race.where(name: "Humain").pluck(:id, :own_skill)).to eq([ [ human_id, "Nouvelle capacité." ] ])
      expect(Race.count).to eq(2)
    end

    it "maps races and jobs: modifiers on the 6 characteristics (missing ones at 0), own skill, hit die" do
      expect(Race.find_by!(name: "Taupin")).to have_attributes(
        strength_modifier: -2, dexterity_modifier: 2, constitution_modifier: 0, intelligence_modifier: 2,
        wisdom_modifier: 0, charisma_modifier: 0, own_skill: "Maître des galeries : se repère sous terre."
      )
      expect(Job.find_by!(name: "Mineur")).to have_attributes(
        strength_modifier: 2, constitution_modifier: 1, charisma_modifier: -1, dexterity_modifier: 0,
        hit_die: "d10", own_skill: "Filon : repère une veine de cuivre."
      )
    end

    it "maps weapons, converting the French rarity label into its English key" do
      expect(Armory.find_by!(name: "Couteau de poche"))
        .to have_attributes(kind: "melee", range_type: nil, damage: "1d4+1", range: 1, rarity: "common")
      expect(Armory.find_by!(name: "Revolver de poche"))
        .to have_attributes(kind: "ranged", range_type: "targeted", damage: "1d6", range: 8, rarity: "uncommon")
      expect(Armory.find_by!(name: "Bâton de dynamite"))
        .to have_attributes(kind: "explosive", range_type: "area", damage: "2d6+2", range: 4, rarity: "epic")
    end

    it "maps creatures: abilities, hit points, behavior, rarity key and description" do
      expect(Creature.find_by!(name: "Wendigo des mesas")).to have_attributes(
        strength: 24, dexterity: 16, constitution: 22, intelligence: 8, wisdom: 14, charisma: 6,
        hit_points: 180, behavior: "Traque", rarity: "legendary", description: "Ombre affamée des hauts plateaux."
      )
      expect(Creature.find_by!(name: "Coyote famélique")).to have_attributes(rarity: "common", hit_points: 5)
    end
  end

  describe "criterion 5: given the fixture loaded, when reading the restrictions of the imported weapons" do
    let!(:pool_skill) { create(:skill) }
    let!(:skills_before) { Skill.pluck(:id) }

    before { seed_loader.load!(seed_copy) }

    it "reads \"all\" / \"all\" as every race and every job of the universe" do
      knife = Armory.find_by!(name: "Couteau de poche")
      universe = official_universe

      expect(knife).to have_attributes(all_races: true, all_jobs: true)
      expect(knife.allowed_races).to be_empty
      expect(knife.allowed_jobs).to be_empty
      Race.where(universe: universe).find_each do |race|
        Job.where(universe: universe).find_each { |job| expect(knife.equippable_by?(race: race, job: job)).to be(true) }
      end
    end

    it "reads a list as exactly the cited races and jobs of the same universe" do
      revolver = Armory.find_by!(name: "Revolver de poche")

      expect(revolver).to have_attributes(all_races: false, all_jobs: false)
      expect(revolver.allowed_races.map { |race| [ race.name, race.universe_id ] })
        .to eq([ [ "Humain", official_universe.id ] ])
      expect(revolver.allowed_jobs.map { |job| [ job.name, job.universe_id ] })
        .to eq([ [ "Pistolero", official_universe.id ] ])
    end

    it "reads \"all\" races with a job list as every race and only the cited jobs" do
      dynamite = Armory.find_by!(name: "Bâton de dynamite")

      expect(dynamite).to have_attributes(all_races: true, all_jobs: false)
      expect(dynamite.allowed_races).to be_empty
      expect(dynamite.allowed_jobs.map(&:name)).to eq([ "Mineur" ])
    end

    it "creates no entry of the global skill pool" do
      expect(Skill.pluck(:id)).to eq(skills_before)
    end
  end

  describe "strict validation of weapon and creature values (scope of the ticket)" do
    {
      "a malformed damage" => [ "Couteau de poche", "damage", "1d" ],
      "an unknown kind" => [ "Couteau de poche", "kind", "laser" ],
      "a range type inconsistent with the kind" => [ "Couteau de poche", "range_type", "area" ],
      "a range below 1" => [ "Revolver de poche", "range", 0 ],
      "an unknown rarity label" => [ "Revolver de poche", "rarity", "mythique" ]
    }.each do |label, (name, key, value)|
      it "refuses a weapon with #{label}, naming weapons.json and the weapon, without writing anything" do
        before = referential_counts
        folder = seed_copy { |seed| seed.edit_entry("weapons.json", name) { |weapon| weapon[key] = value } }

        expect_refused(folder, "weapons.json", name)
        expect(referential_counts).to eq(before)
      end
    end

    it "accepts an area weapon of the ranged and thrown kinds" do
      folder = seed_copy do |seed|
        seed.edit_entry("weapons.json", "Revolver de poche") { |weapon| weapon["range_type"] = "area" }
      end

      seed_loader.load!(folder)

      expect(Armory.find_by!(name: "Revolver de poche").range_type).to eq("area")
    end

    {
      "a characteristic above 30" => ->(creature) { creature["abilities"]["strength"] = 31 },
      "a characteristic below 1" => ->(creature) { creature["abilities"]["wisdom"] = 0 },
      "hit points above 999" => ->(creature) { creature["hp"] = 1000 },
      "hit points below 1" => ->(creature) { creature["hp"] = 0 },
      "a behavior longer than 280 characters" => ->(creature) { creature["behavior"] = "a" * 281 },
      "an unknown rarity label" => ->(creature) { creature["rarity"] = "mythique" }
    }.each do |label, alteration|
      it "refuses a creature with #{label}, naming creatures.json and the creature, without writing anything" do
        before = referential_counts
        folder = seed_copy { |seed| seed.edit_entry("creatures.json", "Wendigo des mesas", &alteration) }

        expect_refused(folder, "creatures.json", "Wendigo des mesas")
        expect(referential_counts).to eq(before)
      end
    end
  end

  describe "loading every universe of seeds/ through db:seed (scope of the ticket)" do
    it "loads every subfolder holding a universe.json and ignores the rest" do
      root = Dir.mktmpdir("seeds-root")
      seed_copy(root: root)
      FileUtils.mkdir_p(File.join(root, "notes"))
      File.write(File.join(root, "skills.yml"), "skills: []\n")

      seed_loader.load_all!(root)

      expect(Universe.where(official: true).pluck(:name)).to eq([ "Monde d'essai" ])
    end

    it "is called by db/seeds.rb" do
      allow(seed_loader).to receive(:load_all!)

      load Rails.root.join("db/seeds.rb")

      expect(seed_loader).to have_received(:load_all!)
    end
  end
end
