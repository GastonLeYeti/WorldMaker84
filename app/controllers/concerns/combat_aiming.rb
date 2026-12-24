# Shared by the reads of the tactical combat (cells, weapons, range, area):
# they serve the current participant of the active combat, to the game master
# for anybody and to a player for his own character only (404 otherwise, so
# that nothing tells whose turn it is). They change and broadcast nothing.
module CombatAiming
  extend ActiveSupport::Concern
  include CombatScoped

  included do
    rescue_from CombatTactics::InvalidAim, with: :render_refusal
  end

  private

  def game_master? = current_party_role == "gm"

  # The participant whose turn it is; nobody during the placement phase.
  def current_participant
    authorized_participant(active_combat.current_participant)
  end

  def authorized_participant(participant)
    raise ActiveRecord::RecordNotFound if participant.nil?

    authorize participant, :aim?
    participant
  end

  def tactics_of(participant)
    pawn = participant.character&.token_position unless game_master?
    CombatTactics.new(participant, CombatViewpoint.new(party_map, pawn: pawn))
  end

  # Weapons the member may choose for +participant+.
  def weapons_of(participant) = CombatWeapons.new(party, character: game_master? ? nil : participant.character)

  # The weapon named by the request; its range, shape and size are its own.
  def requested_weapon(participant)
    weapons_of(participant).find(positive_integer(params[:armory_id]) || raise(ActiveRecord::RecordNotFound))
  end
end
