# "Partie" tab of the game master: landing screen of a party (name, generation
# status, members) and frame of the management blocks delivered by later
# tickets. Read-only page, reserved to the game master of the party: any other
# role is answered exactly like an unknown party (404).
class GmPartyTabsController < PartyShellController
  include PartyMemberList
  include PartyGuestBlock

  # Named slots reserved for the blocks of the next tickets. They are rendered
  # empty and hidden: no control, no placeholder until the ticket that delivers
  # the block fills its slot (`players` and `tv_mode` are filled by their islands).
  SECTIONS = %w[generation players tv_mode sessions sensitive_actions].freeze

  shell_tab :party

  before_action :require_gm_role

  def show
    @members = members
    @sections = SECTIONS
    @closable = closable?
    @pitch = GmProjection.pitch(party)
    @pitch_publishable = policy(party).publish_pitch?
    # The link itself is never handed to the page: the island reads its state
    # by GET /parties/:id/tv_link (the secret is stored hashed).
    @tv_mode_props = { partyId: party.id, labels: I18n.t("gm_party_tabs.show.tv_mode").to_h }
    @players_props = party_guest_block_props
    @cancellable = cancellable?
    @deletable = deletable?
  end

  private

  # The closing control exists only for the game master of a ready party that
  # is not closed yet; the server still decides when the form is posted.
  def closable?
    policy(party).close? && party.ready? && !party.closed?
  end

  # The cancellation control exists only for the game master of a party still
  # being generated; the server still decides when the form is posted.
  def cancellable?
    policy(party).cancel? && party.generating?
  end

  # The deletion control exists only for the game master of a failed party; the
  # server still decides when the form is posted.
  def deletable?
    policy(party).delete_failed? && party.failed?
  end

  def require_gm_role
    raise Pundit::NotAuthorizedError, "the game master party tab is reserved to the game master" unless current_party_role == "gm"
  end
end
