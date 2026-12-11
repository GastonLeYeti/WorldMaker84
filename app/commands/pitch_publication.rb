# Publishes the pitch of a party: the current draft is copied, as it stands in
# the database, into the published version read by the players, stamped with
# the time of the publication (UTC). Publishing again replaces the published
# version with the current draft. Neither the draft, the status, the universe
# nor the Bible are written, and no generation is started. Nothing ever
# removes the published version.
class PitchPublication
  def initialize(party, at: Time.current)
    @party = party
    @at = at
  end

  # Copies the draft on the locked row, so a draft saved at the same moment is
  # either published whole or not at all. Returns the party.
  def call
    @party.with_lock do
      @party.update!(published_pitch: @party.pitch.to_s, pitch_published_at: @at)
    end
    @party
  end
end
