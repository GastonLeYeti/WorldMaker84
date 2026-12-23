# Creation of a party by a game master (docs/parties-et-generation.md, « Parcours
# de création »): the party is written at once with the status "generating",
# its creator as sole game master, its own universe and the guest list prepared
# at the step « Joueurs » (stored only: nothing is sent), then its generation
# is enqueued. Nothing is written when an entry is invalid.
#
# +source+ is an official Universe already resolved through the policy scope
# (its referential is copied into a universe of the game master) or
# PartiesController::BLANK (a new empty universe of the game master).
class PartyCreation
  ALL = "all".freeze
  COUNT_FIELDS = %i[weapons_count creatures_count].freeze
  WHOLE_NUMBER = /\A-?\d+\z/

  def initialize(owner:, source:, attributes:)
    @owner = owner
    @source = source
    @attributes = attributes
  end

  # Returns the Party: persisted on success, carrying its errors otherwise. A
  # form already submitted gives back the party it created, without writing
  # nor enqueuing anything.
  def call
    existing = already_created
    return existing if existing

    party = build_party
    return party unless entries_valid?(party)

    ActiveRecord::Base.transaction { persist(party) }
    PartyGeneration.launch(party)
    party
  rescue ActiveRecord::RecordNotUnique
    already_created || raise
  end

  private

  # The status is set here only, never read from the request.
  def build_party
    Party.new(name: @attributes[:name], pitch: @attributes[:pitch].presence, size: @attributes[:size],
              status: :generating, creation_key: creation_key, **draws)
  end

  # Digest of the account and of the key of the submitted form (a UUID written
  # in the form by the server). The account is part of the digest: the same key
  # sent by another account is another value, so the unique index never blocks
  # it nor reveals that the key exists.
  def creation_key
    key = @attributes[:creation_key].presence
    key && Digest::SHA256.hexdigest("#{@owner.id}:#{key}")
  end

  # The party this very form already created for this game master, if any.
  def already_created
    creation_key && Party.led_by(@owner).find_by(creation_key: creation_key)
  end

  # Number drawn per section: 50 when absent, nil for "all", the Integer when
  # the entry is a whole number (a negative one is refused by the model). An
  # invalid entry is left out here and reported by #entries_valid?.
  def draws
    COUNT_FIELDS.each_with_object({}) do |field, values|
      raw = @attributes[field]
      values[field] = draw_value(raw) unless invalid_count?(raw)
    end
  end

  def draw_value(raw)
    return Party::DEFAULT_DRAW if raw.blank?

    raw == ALL ? nil : raw.to_i
  end

  # Neither absent, "all" nor a whole number.
  def invalid_count?(raw) = raw.present? && raw != ALL && !raw.to_s.match?(WHOLE_NUMBER)

  # Validates every entry except the universe, attached in the transaction.
  def entries_valid?(party)
    party.validate
    party.errors.delete(:universe)
    invitees.errors.each { |message| party.errors.add(:base, message) }
    COUNT_FIELDS.each { |field| party.errors.add(field, :not_an_integer) if invalid_count?(@attributes[field]) }
    party.errors.empty?
  end

  def persist(party)
    party.universe = starting_universe(party)
    party.save!
    PartyMembership.create!(party: party, user: @owner, role: :gm)
    invitees.accounts.each { |account| party.prepared_invitees.create!(user: account) }
  end

  def invitees
    @invitees ||= PreparedInviteeResolution.new(readable_ids: @attributes[:invitee_ids], game_master: @owner).call
  end

  def starting_universe(party)
    return Universe.create!(name: party.name, owner: @owner, official: false) if @source == PartiesController::BLANK

    OfficialUniverseCopier.call(universe_id: @source.id, owner: @owner)
  end
end
