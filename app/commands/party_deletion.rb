# Deletes a failed party and everything that belongs to it, for good: no
# archive, no flag. The check and the deletion share one transaction on a
# locked row, so a concurrent change of status cannot interleave.
class PartyDeletion
  def initialize(party)
    @party = party
  end

  # Returns whether the party was deleted; false when it is not "failed"
  # (nothing is touched then).
  def call
    Party.transaction do
      locked = Party.failed.lock.find_by(id: @party.id)
      next false if locked.nil?

      PartyOwnedRecords.delete_for(locked)
      locked.delete
      true
    end
  end
end
