# frozen_string_literal: true

module MapGen
  # Pure procedural map generator: no database, no global randomness. Every
  # random draw comes from a Random seeded with the integer `seed`, so the same
  # settings and seed always give the same map.
  #
  # Only walls block movement. Cities and the start point are placed first, then
  # walls are scattered (grouped by the ambiance), and finally a corridor is
  # carved from the start point to every city that walls would cut off.
  class Generator
    Result = Struct.new(:cells, :start_points)

    # Per ambiance: share of the free cells decorated as terrain / building, and
    # how strongly walls grow in clusters (0 = scattered, 1 = one solid mass).
    # Keys only: the French labels live in config/locales/fr.yml.
    PROFILES = {
      "forest" => { terrain: 0.55, building: 0.0, cluster: 0.3 },
      "underground" => { terrain: 0.05, building: 0.0, cluster: 0.85 },
      "coast" => { terrain: 0.3, building: 0.02, cluster: 0.6 },
      "city" => { terrain: 0.05, building: 0.3, cluster: 0.2 },
      "ruins" => { terrain: 0.15, building: 0.12, cluster: 0.4 }
    }.freeze.each_value(&:freeze)
    AMBIANCES = PROFILES.keys.freeze

    MAX_SIZE = 100
    MAX_CITIES = 2

    def self.call(**settings)
      new(**settings).call
    end

    def initialize(width:, height:, ambiance:, cities:, density:, seed:)
      @width = width
      @height = height
      @ambiance = ambiance.to_s
      @cities = cities
      @density = density
      @seed = seed
      validate!
    end

    def call
      @rng = Random.new(@seed)
      @cells = Array.new(@height) { Array.new(@width, "empty") }
      place_cities_and_start
      scatter_walls
      decorate
      connect_cities
      Result.new(@cells, [ @start ])
    end

    private

    def validate!
      raise ArgumentError, "unknown ambiance" unless PROFILES.key?(@ambiance)
      raise ArgumentError, "invalid seed" unless @seed.is_a?(Integer)
      raise ArgumentError, "invalid cities" unless integer_between?(@cities, 0, MAX_CITIES)
      raise ArgumentError, "invalid density" unless integer_between?(@density, 0, 100)
      raise ArgumentError, "invalid width" unless integer_between?(@width, 1, MAX_SIZE)
      raise ArgumentError, "invalid height" unless integer_between?(@height, 1, MAX_SIZE)
      raise ArgumentError, "grid too small for the cities" if @cities > @width * @height
    end

    def integer_between?(value, min, max)
      value.is_a?(Integer) && value.between?(min, max)
    end

    def profile
      PROFILES.fetch(@ambiance)
    end

    def all_positions
      (0...@height).flat_map { |y| (0...@width).map { |x| [ x, y ] } }
    end

    # Cities take distinct random cells; the start point takes another one when
    # the grid has room, otherwise it shares a city cell (a city is passable).
    def place_cities_and_start
      positions = all_positions.shuffle(random: @rng)
      @city_positions = positions.shift(@cities)
      @city_positions.each { |x, y| @cells[y][x] = "city" }
      @start = positions.first || @city_positions.first
      @reserved = (@city_positions + [ @start ]).uniq
    end

    # Free cells live in an array with an index lookup, so picking a random
    # free cell and removing one are both O(1) (swap with the last cell).
    def scatter_walls
      @free = all_positions - @reserved
      @free_index = @free.each_with_index.to_h
      target = [ (@free.size * @density / 100.0).round, @free.size ].min
      @walls = []
      target.times { place_wall }
    end

    def place_wall
      x, y = next_wall_position
      @cells[y][x] = "wall"
      @walls << [ x, y ]
      remove_free([ x, y ])
    end

    def remove_free(position)
      index = @free_index.delete(position)
      last = @free.pop
      return if last == position

      @free[index] = last
      @free_index[last] = index
    end

    def next_wall_position
      return @free.sample(random: @rng) if @walls.empty? || @rng.rand >= profile[:cluster]

      neighbours = orthogonal(*@walls.sample(random: @rng)).select { |position| @free_index.key?(position) }
      neighbours.sample(random: @rng) || @free.sample(random: @rng)
    end

    def orthogonal(x, y)
      [ [ x + 1, y ], [ x - 1, y ], [ x, y + 1 ], [ x, y - 1 ] ]
    end

    # Terrain and buildings only dress up empty cells; they never block.
    def decorate
      @cells.each_with_index do |row, y|
        row.each_index { |x| row[x] = decoration if row[x] == "empty" && !@reserved.include?([ x, y ]) }
      end
    end

    def decoration
      roll = @rng.rand
      return "terrain" if roll < profile[:terrain]
      return "building" if roll < profile[:terrain] + profile[:building]

      "empty"
    end

    # Walls can cut a city off: dig an orthogonal path from the city to the
    # start point (horizontal leg, then vertical leg), only turning walls
    # into empty cells.
    def connect_cities
      @city_positions.each { |city| carve_path(city, @start) }
    end

    def carve_path(from, to)
      x, y = from
      until [ x, y ] == to
        if x == to[0]
          y += to[1] <=> y
        else
          x += to[0] <=> x
        end
        @cells[y][x] = "empty" if @cells[y][x] == "wall"
      end
    end
  end
end
