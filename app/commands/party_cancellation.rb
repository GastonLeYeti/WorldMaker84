# Cancels a party that is still being generated: the party and everything that
# belongs to it are deleted for good, leaving no archive and no trace. The
# check and the deletion share one transaction on a locked row, so a
# generation job settling the party at the same moment cannot interleave.
class PartyCancellation
  def initialize(party)
    @party = party
  end

  # Returns whether the party was deleted; false when it is no longer
  # "generating" (nothing is touched then).
  def call
    Party.transaction do
      locked = Party.generating.lock.find_by(id: @party.id)
      next false if locked.nil?

      delete_owned_records(locked)
      locked.delete
      true
    end
  end

  private

  # Children first: the foreign keys to parties are ON DELETE RESTRICT.
  def delete_owned_records(party)
    sessions = GameSession.where(party_id: party.id)
    GameSessionAttendance.where(game_session_id: sessions.select(:id)).delete_all
    GameSessionResponseToken.where(game_session_id: sessions.select(:id)).delete_all
    sessions.delete_all
    TvLink.where(party_id: party.id).delete_all
    PartyMembership.where(party_id: party.id).delete_all
  end
end
