# Resolves the guest list typed by the game master at the step « Joueurs » of
# the creation of a party: readable identifiers, 10 at most, no duplicate,
# never the game master himself, each one an existing account that is not
# deleted (a deleted account is reported exactly like an unknown one). Gives
# the accounts in the order typed and one message per faulty identifier. A list
# longer than the maximum is refused as a whole, before any account is looked
# up: the answer cannot be used to find out which identifiers exist.
class PreparedInviteeResolution
  attr_reader :accounts, :errors

  def initialize(readable_ids:, game_master:)
    @submitted = Array(readable_ids)
    @readable_ids = @submitted.grep(String).map { |id| id.strip.upcase }.compact_blank
    @game_master = game_master
    @accounts = []
    @errors = []
  end

  # Returns self; #valid? tells whether the list can be stored.
  def call
    return refuse_oversized_list if @submitted.size > PartyPreparedInvitee::MAX

    found = User.where(deleted_at: nil, readable_id: queryable_ids).index_by(&:readable_id)
    @readable_ids.each_with_index { |readable_id, index| resolve(readable_id, index, found) }
    self
  end

  def valid? = errors.empty?

  private

  # Counted on the entries received, before any cleaning or deduplication.
  def refuse_oversized_list
    @errors << message(:too_many)
    self
  end

  # PostgreSQL refuses a null byte: such an entry is never looked up, hence
  # reported as any unknown identifier.
  def queryable_ids = @readable_ids.uniq.reject { |readable_id| readable_id.include?("\0") }

  def resolve(readable_id, index, found)
    return @errors << message(:duplicate, readable_id) if @readable_ids.index(readable_id) < index

    account = found[readable_id]
    return @errors << message(:unknown, readable_id) if account.nil?
    return @errors << message(:self, readable_id) if account.id == @game_master.id

    @accounts << account
  end

  def message(key, readable_id = nil)
    I18n.t("parties.prepared_invitees.errors.#{key}", readable_id: readable_id&.delete("\0"))
  end
end
