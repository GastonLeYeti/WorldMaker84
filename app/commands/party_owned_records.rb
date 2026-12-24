# Deletes, for good, every record that belongs to a party, children first: the
# foreign keys to parties are ON DELETE RESTRICT. Accounts, other parties and
# the reusable universe are never touched. Meant to run inside the caller's
# transaction, just before the party row itself is removed.
class PartyOwnedRecords
  def self.delete_for(party)
    new(party).delete_all
  end

  def initialize(party)
    @party = party
  end

  def delete_all
    delete_session_records
    delete_combat_records
    delete_map_records
    [ Character, PartyInvitation, TvLink, PartyMembership ].each { |model| model.where(party_id: @party.id).delete_all }
  end

  private

  def delete_session_records
    sessions = GameSession.where(party_id: @party.id)
    # Sessions are locked before their answers and links, as everywhere else.
    sessions.lock.order(:id).pluck(:id)
    GameSessionAttendance.where(game_session_id: sessions.select(:id)).delete_all
    GameSessionResponseToken.where(game_session_id: sessions.select(:id)).delete_all
    sessions.delete_all
  end

  # Participants reference the combat, the characters and the creature instances.
  def delete_combat_records
    combats = Combat.where(party_id: @party.id)
    combats.update_all(current_participant_id: nil)
    CombatParticipant.where(combat_id: combats.select(:id)).delete_all
    combats.delete_all
  end

  # Pawns and creature instances reference the map (pawns the characters too).
  def delete_map_records
    maps = MapState.where(party_id: @party.id)
    TokenPosition.where(map_state_id: maps.select(:id)).delete_all
    CreatureToken.where(map_state_id: maps.select(:id)).delete_all
    maps.delete_all
  end
end
