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

      PartyOwnedRecords.delete_for(locked)
      locked.delete
      true
    end
  end
end
