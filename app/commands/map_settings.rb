# Settings of a map request (generation or empty grid), read from raw request
# parameters. Every value is validated on the server against the bounds of the
# map model and of the generator; the error messages are French (fr.yml).
class MapSettings
  SEED_LIMIT = 2**31

  attr_reader :errors, :field_errors, :width, :height, :ambiance, :cities, :density, :seed

  def initialize(params, seed_required: false)
    @params = params
    @errors = []
    @field_errors = {}
    @width = integer(:width, 1, MapState::MAX_SIZE, max: MapState::MAX_SIZE)
    @height = integer(:height, 1, MapState::MAX_SIZE, max: MapState::MAX_SIZE)
    @seed_required = seed_required
  end

  def valid? = errors.empty?

  # Reads the generation-only settings (ambiance, cities, density, seed).
  def with_generation
    @ambiance = params[:ambiance].to_s
    add_error(:ambiance) unless MapGen::Generator::AMBIANCES.include?(@ambiance)
    @cities = integer(:cities, 0, MapGen::Generator::MAX_CITIES, max: MapGen::Generator::MAX_CITIES)
    check_cities_capacity
    @density = integer(:density, 0, 100, max: 100)
    @seed = read_seed
    self
  end

  # Arguments of MapGen::Generator. The cities are never reduced silently: a
  # request beyond the grid capacity is refused beforehand (422).
  def generator_arguments
    { width: width, height: height, ambiance: ambiance, cities: cities, density: density, seed: seed }
  end

  private

  attr_reader :params

  # A map holds at most one city per cell (width x height).
  def check_cities_capacity
    return unless width && height && cities && cities > width * height

    add_error(:cities_capacity, field: :cities, capacity: width * height)
  end

  def integer(key, min, max, **interpolation)
    value = parse_integer(params[key], 12)
    return value if value&.between?(min, max)

    add_error(key, **interpolation)
    nil
  end

  # A missing seed is drawn by the server (re-roll); a present one must be an integer.
  def read_seed
    raw = params[:seed]
    return SecureRandom.random_number(SEED_LIMIT) if raw.blank? && !@seed_required
    value = parse_integer(raw, 18)
    return value if value

    add_error(:seed)
    nil
  end

  # An integer given as a JSON number or as a digit string (at most `digits`
  # digits); anything else (float, array, hash, boolean, malformed text) is nil.
  def parse_integer(raw, digits)
    text = raw.is_a?(Integer) ? raw.to_s : raw
    return unless text.is_a?(String) && text.match?(/\A-?\d{1,#{digits}}\z/)

    Integer(text, 10)
  end

  # Records a message both in the flat list and under the faulty parameter.
  def add_error(key, field: key, **interpolation)
    text = message(key, **interpolation)
    errors << text
    (field_errors[field.to_s] ||= []) << text
  end

  def message(key, **interpolation)
    I18n.t("parties.map.errors.#{key}", **interpolation)
  end
end
