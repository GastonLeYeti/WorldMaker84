# Prepares a party ready to play at home, for a game master account that
# already exists: official universe copied for the party, pitch published,
# forest map generated then published, active party code and TV link. Used by
# the play:prepare task while the creation wizard is not finished; it only goes
# through the existing domain (copier, generation job, map, code, TV link).
#
# Never creates an account, never prints nor returns an e-mail address. Running
# it again reports the existing party instead of creating a second one, unless
# a new one is explicitly requested.
class PlayPartyPreparation
  NAME = "Les Cendres de Valmorne".freeze

  PITCH = <<~TEXT.freeze
    Valmorne était un val de forêts profondes, de moulins et de chapelles de pierre. Une nuit d'automne, un feu sans fumée l'a parcouru d'un bout à l'autre sans brûler un seul arbre : au matin, les villages étaient vides et une fine cendre grise couvrait les toits.

    Depuis, la cendre ne s'envole pas. Les bêtes de la forêt sont devenues étranges, les chemins changent de place et des lueurs bougent entre les troncs à la tombée du jour. Le seigneur de la vallée voisine paie qui ramènera la vérité sur ce qui s'est passé, et peut-être les disparus.

    Vous entrez dans Valmorne par la vieille route forestière, à l'aube.
  TEXT

  # Settings of the generated map (forest ambiance, 40 x 30, one city).
  MAP_SETTINGS = { width: 40, height: 30, ambiance: "forest", cities: 1, density: 50 }.freeze

  # Raised with a French message for the person running the task.
  class Failure < StandardError; end

  # Outcome: +created+ is false when an existing party is reported; +tv_slug+
  # is only known for a link opened by this call (the secret is not stored).
  Result = Struct.new(:party, :game_master, :code, :tv_slug, :created, keyword_init: true)

  def initialize(game_master_id:, universe_name: nil, recreate: false, seed: nil)
    @game_master_id = game_master_id
    @universe_name = universe_name
    @recreate = recreate
    @seed = seed || SecureRandom.random_number(MapSettings::SEED_LIMIT)
  end

  def call
    game_master = find_game_master
    existing = Party.active_led_by(game_master).where(name: NAME).order(:id).last
    return report(existing, game_master) if existing && !@recreate

    source = find_official_universe
    party = ActiveRecord::Base.transaction { create_party(game_master, source) }
    link = TvLinkLifecycle.new(party).open
    Result.new(party: party, game_master: game_master, code: PartyInvitation.active_code_of(party)&.code,
               tv_slug: link.link.slug_for(link.secret), created: true)
  end

  private

  # The account designated by its readable identifier ("#ABC-1234", the "#"
  # being optional). Fails without ever suggesting an account.
  def find_game_master
    identifier = @game_master_id.to_s.strip.upcase
    raise Failure, "Indiquez le compte MJ par son identifiant lisible : MJ=#ABC-1234." if identifier.empty?

    identifier = "##{identifier}" unless identifier.start_with?("#")

    User.find_by(readable_id: identifier) ||
      raise(Failure, "Aucun compte n'a l'identifiant #{identifier}. Créez d'abord le compte MJ dans l'application (inscription), puis relancez la tâche.")
  end

  # The official universe named +universe_name+, or the only official one.
  def find_official_universe
    officials = Universe.where(official: true).order(:name)
    return officials.find_by(name: @universe_name) || raise(Failure, unknown_universe(officials)) if @universe_name.present?
    return officials.first if officials.one?

    raise Failure, officials.none? ? "Aucun univers officiel n'est chargé : indiquez son dossier avec UNIVERS_DOSSIER=<chemin>." : unknown_universe(officials)
  end

  def unknown_universe(officials)
    "Choisissez l'univers officiel avec UNIVERS=\"<nom>\" parmi : #{officials.pluck(:name).join(', ').presence || 'aucun'}."
  end

  # Party, membership, universe copy, pitch, generation, map and code, all or nothing.
  def create_party(game_master, source)
    universe = OfficialUniverseCopier.call(universe_id: source.id, owner: game_master)
    party = Party.create!(name: NAME, universe: universe, pitch: PITCH, status: :generating)
    PartyMembership.create!(party: party, user: game_master, role: :gm)
    PitchPublication.new(party).call
    PartyGenerationJob.perform_now(party.id)
    raise Failure, "La génération de la partie a échoué." unless party.reload.ready?

    publish_map(party)
    PartyInvitation.issue_code(party: party, creator: game_master)
    party
  end

  def publish_map(party)
    grid = MapGen::Generator.call(**MAP_SETTINGS, seed: @seed)
    map = MapState.create!(party: party, width: MAP_SETTINGS[:width], height: MAP_SETTINGS[:height],
                           cells: grid.cells, start_points: grid.start_points)
    TokenPosition.place_missing!(map)
    map.publish!
  end

  def report(party, game_master)
    Result.new(party: party, game_master: game_master, code: PartyInvitation.active_code_of(party)&.code, tv_slug: nil, created: false)
  end
end
