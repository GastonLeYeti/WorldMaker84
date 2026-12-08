require "rails_helper"
require "yaml"

# Acceptance (Trello 2l0GCSud "Seed du pool global de 20 compétences : fichier
# seeds/skills.yml modifiable par la cliente, chargé de façon idempotente").
#
# Contract asked of the developer:
# - the data file lives at `seeds/skills.yml`, at the root of the repository,
#   as written in the ticket;
# - its labels are read by `labels_of` below: either a list of strings, or a
#   list of mappings carrying a `name`, optionally under a single top-level key
#   (e.g. `skills:`);
# - `bin/rails db:seed` loads it. The examples run the very code that task
#   runs, `Rails.application.load_seed` (db/seeds.rb), inside the example's
#   transaction.
#
# Criterion 4 speaks of "a test file reduced to 19 labels": the examples do not
# impose a way of pointing the loader at another file. They build the same
# situation from the database side instead (a skill present in the database and
# absent from the file, file labels absent from the database), which is the
# property the criterion protects.
RSpec.describe "Seed of the global pool of 20 skills" do
  # Data file the client edits.
  def skills_file = Rails.root.join("seeds/skills.yml")

  # The 20 labels decided on 09/10/2026 (Trello 2l0GCSud, card Za0KuC2V).
  def expected_labels
    %w[
      Acrobaties Arcanes Artisanat Athlétisme Discrétion Dressage Escamotage Histoire Intimidation
      Investigation Médecine Nature Navigation Perception Perspicacité Persuasion Survie Technologie
      Tromperie Vision
    ]
  end

  # Labels held by a parsed seeds/skills.yml document.
  def labels_of(document)
    document = document.values.first if document.is_a?(Hash) && document.size == 1
    raise "seeds/skills.yml must hold a list of labels, got #{document.class}" unless document.is_a?(Array)

    document.map { |entry| entry.is_a?(Hash) ? (entry["name"] || entry[:name]) : entry }
  end

  def file_labels = labels_of(YAML.safe_load_file(skills_file))

  def run_seed = Rails.application.load_seed

  def snapshot = Skill.order(:id).map(&:attributes)

  describe "criterion 5: given the file seeds/skills.yml, when it is read, then it holds exactly 20 unique " \
           "labels, without duplicate regardless of case, and a header comment in French explaining how to " \
           "add or correct a label" do
    it "exists at seeds/skills.yml" do
      expect(File).to exist(skills_file)
    end

    it "holds exactly 20 non-blank labels" do
      expect(file_labels.size).to eq(20)
      expect(file_labels).to all(be_a(String).and(satisfy { |label| label.strip.present? }))
    end

    it "holds no duplicate, regardless of case" do
      expect(file_labels.map { |label| label.strip.downcase }.uniq.size).to eq(file_labels.size)
    end

    it "holds exactly the 20 labels decided on 09/10/2026, Vision included" do
      expect(file_labels).to match_array(expected_labels)
      expect(file_labels).to include("Vision")
    end

    it "starts with a header comment in French explaining how to add or correct a label" do
      header = File.read(skills_file).lines.take_while { |line| line.strip.empty? || line.lstrip.start_with?("#") }
      text = header.join

      expect(header.count { |line| line.lstrip.start_with?("#") }).to be >= 2
      expect(text).to match(/ajout/i)
      expect(text).to match(/corrig|modifi/i)
      expect(text).to match(/libellé/i)
    end
  end

  describe "criterion 2: given an empty database, when `bin/rails db:seed` runs, then the database holds " \
           "exactly 20 skills whose labels are exactly those of seeds/skills.yml (Acrobaties … Vision, " \
           "Vision included)" do
    it "creates exactly the 20 skills of the file" do
      expect(Skill.count).to eq(0)

      run_seed

      expect(Skill.count).to eq(20)
      expect(Skill.pluck(:name)).to match_array(file_labels)
      expect(Skill.pluck(:name)).to match_array(expected_labels)
      expect(Skill.find_by(name: "Vision")).to be_present
    end
  end

  describe "criterion 3: given an already seeded database, when `bin/rails db:seed` runs a second time, " \
           "then there are still 20 skills, no duplicate, and the ids of the existing skills have not changed" do
    it "is idempotent and keeps every existing skill as it was" do
      run_seed
      before = snapshot
      expect(before.size).to eq(20)

      run_seed

      expect(Skill.count).to eq(20)
      expect(Skill.pluck(:name).map(&:downcase).uniq.size).to eq(20)
      expect(snapshot).to eq(before)
    end
  end

  describe "criterion 4: given a skill present in the database but absent from the file, when the loading " \
           "runs, then this skill is neither deleted nor renamed, and the labels of the file absent from the " \
           "database are created" do
    let!(:outsider) { create(:skill, name: "Religion", description: "Used by existing sheets") }
    let!(:already_there) { create(:skill, name: "Perception", description: "Kept as is") }

    it "relies on a skill that is really absent from the file" do
      expect(file_labels).not_to include("Religion")
      expect(file_labels).to include("Perception")
    end

    it "neither deletes nor renames the skill absent from the file" do
      kept = outsider.attributes

      run_seed

      expect(Skill.find_by(id: outsider.id)&.attributes).to eq(kept)
    end

    it "leaves an existing skill of the file untouched (same id, name and description)" do
      kept = already_there.attributes

      run_seed

      expect(Skill.find_by(id: already_there.id)&.attributes).to eq(kept)
      expect(Skill.where("lower(name) = ?", "perception").count).to eq(1)
    end

    it "creates every label of the file missing from the database" do
      run_seed

      expect(Skill.pluck(:name)).to include(*file_labels)
      expect(Skill.count).to eq(21)
    end
  end
end

# Criterion 1 is about forged HTTP requests: a request spec, run against the
# seeded pool.
RSpec.describe "Seeded skill pool over HTTP", type: :request do
  include AccountsHelpers

  # Obvious paths a forged request would try, routed or not.
  def candidate_collections = %w[/skills /competences /univers/competences /admin/skills /seeds/skills]

  # Paths of the application routes that mention a skill or a seed, with every
  # dynamic segment replaced by the id of a seeded skill.
  def routed_paths(verbs, id)
    Rails.application.routes.routes.filter_map do |route|
      path = route.path.spec.to_s.sub("(.:format)", "")
      next unless path.match?(/skill|competence|seed/i)
      next unless verbs.any? { |verb| route.verb.to_s.include?(verb) }

      path.gsub(/:\w+/) { id.to_s }
    end
  end

  # Every write a forged request can attempt on the pool.
  def forged_writes(id)
    collections = (candidate_collections + routed_paths(%w[POST], id)).uniq
    members = (candidate_collections.map { |path| "#{path}/#{id}" } + routed_paths(%w[PATCH PUT DELETE], id)).uniq
    collections.map { |path| [ :post, path ] } +
      members.flat_map { |path| [ [ :patch, path ], [ :put, path ], [ :delete, path ] ] }
  end

  def snapshot = Skill.order(:id).map(&:attributes)

  def forge(verb, path, id)
    params = { skill: { name: "Forged", description: "forged" }, name: "Forged", id: id }
    public_send(verb, path, params: params)
  end

  def expect_every_write_refused
    id = Skill.find_by!(name: "Vision").id
    before = snapshot
    expect(before.size).to eq(20)

    forged_writes(id).each do |verb, path|
      forge(verb, path, id)
      expect(response).not_to be_successful, "#{verb.upcase} #{path} answered #{response.status}"
      expect(snapshot).to eq(before), "#{verb.upcase} #{path} changed the pool"
    end
    expect(Skill.count).to eq(20)
    expect(Skill.where(name: "Forged")).to be_empty
  end

  before { Rails.application.load_seed }

  describe "criterion 1: given a signed-in game master, and an anonymous visitor, when each sends a request " \
           "creating, updating or deleting a skill (forged route), then no route accepts it (404 or refusal) " \
           "and the number of skills in the database is unchanged" do
    it "refuses every forged write of a signed-in game master and keeps the 20 seeded skills" do
      game_master = create(:universe).owner
      sign_in_via_form(email: game_master.email)
      expect(signed_in?).to be(true)

      expect_every_write_refused
    end

    it "refuses every forged write of an anonymous visitor and keeps the 20 seeded skills" do
      expect_every_write_refused
    end
  end
end
