# Current hit points of a sheet, changed by the game master of its party only
# (a player, even for his own sheet, gets a 404). The sheet is looked up
# through the policy scope AND inside the party of the URL.
class CharacterHitPointsController < ApplicationController
  include PartyScoped
  include HitPointChanges

  # PATCH /parties/:party_id/characters/:id/hit_points  { change: damage|heal, amount }
  def update
    character = policy_scope(Character).where(party_id: party.id).find(params[:id])
    authorize character, :change_hit_points?
    apply_hit_point_change(character)
  end
end
