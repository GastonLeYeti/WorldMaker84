# "Ma fiche" tab of a player: the own sheet of the signed-in account in this
# party, read-only. The sheet is looked up through the CharacterPolicy scope
# restricted to the current account, never from an identifier of the request,
# and every figure comes from OwnCharacterSheetProjection (computed by the
# server). The game master has no such tab: the registry entry is player-only,
# so PartyShellController answers them like an unknown party (404). A player
# without a sheet is sent to the creation screen of the table.
class MySheetsController < PartyShellController
  shell_tab :my_sheet

  def show
    character = policy_scope(Character).includes(:race, :job, :bonus_skill)
                                       .find_by(party_id: party.id, user_id: current_user.id)
    return redirect_to new_character_path(party_id: party.id) if character.nil?

    authorize character, :show?
    @sheet = OwnCharacterSheetProjection.call(character)
  end
end
