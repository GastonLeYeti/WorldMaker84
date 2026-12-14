# "Partie" tab of a player: name of the party, the member's own role and the
# members of the table (pseudo and readable identifier only). Read-only page,
# reserved to the players of the party: nothing reserved to the game master is
# ever loaded here, so nothing can leak into the page. The game master of the
# party is redirected to their own Partie tab.
class PlayerPartyTabsController < PartyShellController
  include PartyMemberList

  shell_tab :party

  before_action :redirect_game_master
  before_action :require_player_role

  def show
    @members = members
    @pitch = published_pitch
  end

  private

  # Published version of the pitch, served by the player projection only (never
  # the draft of the game master); nil, hence no block, until it is published
  # with a text.
  def published_pitch
    pitch = TableProjection.pitch(party)
    pitch if pitch && pitch[:text].present?
  end

  # The game master has their own Partie tab; this page is the player's. Runs
  # after the scoped party loading (PartyScoped), so only the game master of
  # this very party is redirected: any other user keeps the 404 of an unknown
  # party. The redirect carries no data of this page.
  def redirect_game_master
    return unless current_party_role == "gm"

    redirect_to TabRegistry.find(:party, :gm).path_for(party)
  end

  # A role that is neither player nor game master is answered exactly like an
  # unknown party (404).
  def require_player_role
    raise Pundit::NotAuthorizedError, "the player party tab is reserved to the players" unless current_party_role == "player"
  end
end
