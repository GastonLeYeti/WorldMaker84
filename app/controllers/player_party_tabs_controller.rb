# "Partie" tab of a player: name of the party, the member's own role, the next
# session with the answers of the table (React island, the only control of the
# page) and the members (pseudo and readable identifier only). The page is
# reserved to the players of the party: nothing reserved to the game master is
# ever loaded here, so nothing can leak into the page. The game master of the
# party is redirected to their own Partie tab.
class PlayerPartyTabsController < PartyShellController
  include PartyMemberList
  include NextPartySession

  shell_tab :party

  before_action :redirect_game_master
  before_action :require_player_role

  def show
    @members = members
    @pitch = published_pitch
    @next_session_props = next_session_props
  end

  private

  # The wording of the answers is the one of the Planning.
  def next_session_props
    labels = I18n.t("plannings.show.labels").to_h.merge(I18n.t("player_party_tabs.show.next_session.labels").to_h)
    game_master = @members.find { |member| member.role == "gm" }
    { partyId: party.id, session: next_party_session, gameMaster: game_master&.account&.fetch(:pseudo), labels: labels }
  end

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
