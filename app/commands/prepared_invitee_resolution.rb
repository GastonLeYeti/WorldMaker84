# Resolves the guest list typed by the game master at the step « Joueurs » of
# the creation of a party: readable identifiers, 10 at most, no duplicate,
# never the game master himself, each one an existing account that is not
# deleted (a deleted account is reported exactly like an unknown one). Gives
# the accounts in the order typed and one message per faulty identifier.
class PreparedInviteeResolution
  attr_reader :accounts, :errors

  def initialize(readable_ids:, game_master:)
    @readable_ids = Array(readable_ids).grep(String).map { |id| id.strip.upcase }.compact_blank
    @game_master = game_master
    @accounts = []
    @errors = []
  end

  # Returns self; #valid? tells whether the list can be stored.
  def call
    @errors << message(:too_many) if @readable_ids.size > PartyPreparedInvitee::MAX
    found = User.where(deleted_at: nil, readable_id: @readable_ids.uniq).index_by(&:readable_id)
    @readable_ids.each_with_index { |readable_id, index| resolve(readable_id, index, found) }
    self
  end

  def valid? = errors.empty?

  private

  def resolve(readable_id, index, found)
    return @errors << message(:duplicate, readable_id) if @readable_ids.index(readable_id) < index

    account = found[readable_id]
    return @errors << message(:unknown, readable_id) if account.nil?
    return @errors << message(:self, readable_id) if account.id == @game_master.id

    @accounts << account
  end

  def message(key, readable_id = nil)
    I18n.t("parties.prepared_invitees.errors.#{key}", readable_id: readable_id)
  end
end
