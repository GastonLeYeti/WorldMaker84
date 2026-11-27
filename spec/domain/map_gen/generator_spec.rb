require "rails_helper"

# Acceptance specs for the ticket "Génération procédurale d'une carte :
# dimensions, ambiance, 2 villes au plus, densité d'obstacles, graine
# reproductible" (https://trello.com/c/pDkud5vg).
#
# Contract asked of the developer (the ticket leaves the names free; these
# follow docs/decisions-stack-technique.md, ADR-06 `MapGen::*`):
# - `MapGen::Generator.call(width:, height:, ambiance:, cities:, density:, seed:)`
#   is a pure domain service: no database access, randomness drawn only from
#   the integer `seed` (never from the global Random state);
# - `MapGen::Generator::AMBIANCES`: the non-empty list of accepted ambiance keys
#   (the developer chooses them and justifies them in the PR);
# - `width`, `height`: Integer cells, from 1 to 100 inclusive (decision of the
#   client, 11/11/2026: a grid is at most 100 x 100 and at least 1 x 1);
# - `cities`: Integer from 0 to 2; one city = one cell of kind "city", so the
#   map carries exactly `cities` city cells;
# - `density`: Integer percentage of obstacles, from 0 to 100 (the scale of the
#   "Densité d'obstacles" slider of the CarteGeneration mockup);
# - an invalid input raises ArgumentError (or a subclass) and returns no map;
# - the result answers `cells` (cells[y][x], `height` rows of `width` kinds
#   taken from MapState::CELL_KINDS) and `start_points` ([[x, y]]), in the
#   shape accepted by MapState as is.
# A cell is passable when it is not a wall (same rule as MapState and
# Pawns::NearestFreeCell); reachability goes through orthogonal neighbours only.
RSpec.describe "MapGen::Generator" do
  let(:generator) { MapGen::Generator }
  let(:ambiance) { MapGen::Generator::AMBIANCES.first }
  let(:valid_settings) { { width: 40, height: 30, ambiance: ambiance, cities: 2, density: 30, seed: 42 } }

  def generate(**overrides)
    generator.call(**valid_settings, **overrides)
  end

  def snapshot(map)
    [ map.cells.map { |row| row.map(&:to_s) }, map.start_points.map { |point| point.map(&:to_i) } ]
  end

  def passable?(cells, x, y)
    y.between?(0, cells.size - 1) && x.between?(0, cells[y].size - 1) && cells[y][x].to_s != "wall"
  end

  # Every passable cell connected to `from` through orthogonal passable neighbours.
  def reachable_from(cells, from)
    seen = Set[from]
    queue = [ from ]
    until queue.empty?
      x, y = queue.shift
      [ [ x + 1, y ], [ x - 1, y ], [ x, y + 1 ], [ x, y - 1 ] ].each do |nx, ny|
        next if seen.include?([ nx, ny ]) || !passable?(cells, nx, ny)

        seen << [ nx, ny ]
        queue << [ nx, ny ]
      end
    end
    seen
  end

  def city_cells(cells)
    cells.each_with_index.flat_map do |row, y|
      row.each_with_index.filter_map { |kind, x| [ x, y ] if kind.to_s == "city" }
    end
  end

  describe "Étant donné un nombre de villes supérieur à 2, une dimension nulle ou négative, ou une densité " \
           "négative / Quand on demande une génération / Alors la demande est rejetée avec une erreur d'entrée " \
           "et aucune carte n'est produite" do
    {
      "3 villes" => { cities: 3 },
      "un nombre de villes négatif" => { cities: -1 },
      "une largeur nulle" => { width: 0 },
      "une hauteur nulle" => { height: 0 },
      "une largeur négative" => { width: -5 },
      "une hauteur négative" => { height: -5 },
      "une densité négative" => { density: -1 },
      "une largeur de 101 cases (borne 100 x 100, décision du 11/11/2026)" => { width: 101 },
      "une hauteur de 101 cases (borne 100 x 100, décision du 11/11/2026)" => { height: 101 }
    }.each do |label, overrides|
      it "rejette #{label} par une erreur d'entrée, sans produire de carte" do
        result = nil
        expect { result = generate(**overrides) }.to raise_error(ArgumentError)
        expect(result).to be_nil
      end
    end

    it "accepte les bornes 1 x 1 (sans ville) et 100 x 100" do
      expect { generate(width: 1, height: 1, cities: 0) }.not_to raise_error
      expect { generate(width: 100, height: 100) }.not_to raise_error
    end
  end

  describe "Étant donné les mêmes réglages et la même graine / Quand on génère deux fois / Alors les deux " \
           "cartes sont strictement identiques" do
    it "produit des cases et un point de départ identiques" do
      expect(snapshot(generate)).to eq(snapshot(generate))
    end

    it "ne dépend pas de l'état global du hasard" do
      Kernel.srand(1)
      first = snapshot(generate)
      Kernel.srand(999)
      expect(snapshot(generate)).to eq(first)
    end
  end

  describe "Étant donné les mêmes réglages et deux graines différentes / Quand on génère / Alors les deux " \
           "cartes diffèrent" do
    [ [ 1, 2 ], [ 42, 43 ], [ 7, 1_000_007 ] ].each do |seed_a, seed_b|
      it "produit deux cartes différentes pour les graines #{seed_a} et #{seed_b}" do
        expect(snapshot(generate(seed: seed_a))).not_to eq(snapshot(generate(seed: seed_b)))
      end
    end
  end

  describe "Étant donné 2 villes demandées et une densité d'obstacles élevée, sur 50 graines différentes / " \
           "Quand on génère / Alors le point de départ est toujours sur une case praticable et atteignable " \
           "depuis chaque ville" do
    it "place les 2 villes et un départ praticable relié à chacune, pour chacune des 50 graines" do
      failures = (1..50).filter_map do |seed|
        map = generate(cities: 2, density: 80, seed: seed)
        cells = map.cells
        start = map.start_points.first&.map(&:to_i)
        cities = city_cells(cells)
        next "graine #{seed} : #{cities.size} ville(s)" unless cities.size == 2
        next "graine #{seed} : pas de départ praticable" unless start && passable?(cells, *start)

        reachable = reachable_from(cells, start)
        unreached = cities.reject { |city| reachable.include?(city) }
        "graine #{seed} : ville(s) #{unreached} hors d'atteinte" if unreached.any?
      end
      expect(failures).to be_empty
    end
  end

  describe "Étant donné des réglages valides / Quand on génère / Alors la carte respecte les invariants du " \
           "modèle de carte (2 villes au plus, un seul point de départ, tout dans la grille) et est acceptée " \
           "telle quelle par ses validations" do
    let(:party) { create(:party) }

    def expect_valid_map(settings)
      map = generate(**settings)
      width = settings.fetch(:width, valid_settings[:width])
      height = settings.fetch(:height, valid_settings[:height])
      cities = settings.fetch(:cities, valid_settings[:cities])

      expect(map.cells.size).to eq(height)
      expect(map.cells).to all(have_attributes(size: width))
      expect(map.cells.flatten.map(&:to_s) - MapState::CELL_KINDS).to be_empty
      expect(city_cells(map.cells).size).to eq(cities)
      expect(map.start_points.size).to eq(1)
      x, y = map.start_points.first
      expect([ x.between?(0, width - 1), y.between?(0, height - 1) ]).to eq([ true, true ])

      record = MapState.new(party: party, width: width, height: height,
                            cells: map.cells, start_points: map.start_points)
      expect(record).to be_valid, -> { record.errors.full_messages.join(", ") }
    end

    it "est valide pour chaque ambiance proposée" do
      expect(MapGen::Generator::AMBIANCES).not_to be_empty
      MapGen::Generator::AMBIANCES.each { |each_ambiance| expect_valid_map(ambiance: each_ambiance) }
    end

    [ 0, 1, 2 ].each do |count|
      it "est valide avec #{count} ville(s)" do
        expect_valid_map(cities: count, seed: count + 10)
      end
    end

    it "est valide sans obstacle et avec la densité maximale" do
      expect_valid_map(density: 0)
      expect_valid_map(density: 100)
    end

    it "est valide sur une grille de 1 x 1 sans ville et sur une grille de 100 x 100" do
      expect_valid_map(width: 1, height: 1, cities: 0)
      expect_valid_map(width: 100, height: 100)
    end

    it "est valide sur une grille non carrée étroite" do
      expect_valid_map(width: 3, height: 25, cities: 2, density: 80)
    end
  end

  describe "Périmètre : service pur de domaine, sans dépendre de la base de données" do
    it "génère une carte sans aucune requête SQL" do
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { generate }
      expect(queries).to be_empty
    end
  end
end
