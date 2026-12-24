# Shared by the requests of the tactical combat (cells, weapons, range, area,
# aim): but for the list of the weapons, they serve the current participant of
# the active combat, to the game master for anybody and to a player for his own
# character only (404 otherwise, so that nothing tells whose turn it is). They
# store nothing.
module CombatAiming
  extend ActiveSupport::Concern
  include CombatScoped

  included do
    rescue_from CombatTactics::InvalidAim, with: :render_refusal
  end

  class_methods do
    # Limits the reads of a controller, per account and per minute.
    def limit_reads(to:, name:)
      rate_limit to: to, within: 1.minute, only: :show, name: name,
                 by: -> { current_user&.id || request.remote_ip },
                 with: -> { render_errors(I18n.t("combats.errors.too_many_reads"), :too_many_requests) }
    end
  end

  private

  def game_master? = current_party_role == "gm"

  # The participant whose turn it is; nobody during the placement phase.
  def current_participant
    authorized_participant(active_combat.current_participant)
  end

  def authorized_participant(participant, right = :aim?)
    raise ActiveRecord::RecordNotFound if participant.nil?

    authorize participant, right
    participant
  end

  def tactics_of(participant)
    pawn = participant.character&.token_position unless game_master?
    CombatTactics.new(participant, CombatViewpoint.new(party_map, pawn: pawn))
  end

  # Weapons the member may use.
  def weapons = game_master? ? CombatWeapons.for_game_master(party) : CombatWeapons.for_player(party, current_user)

  # The weapon named by the request; its range, shape and size are its own.
  def requested_weapon = weapons.find(positive_integer(params[:armory_id]) || raise(ActiveRecord::RecordNotFound))

  # Effect of the requested aim as the member knows it.
  def known_effect(tactics, weapon)
    tactics.check_aim!(weapon, **requested_aim)
    cells = tactics.touched_cells(weapon, **requested_aim)
    { cells: cells, touched: tactics.standing_on(cells).map(&:id) }
  end

  # The aim of the request: { aim: [x, y] or nil, direction: }.
  def requested_aim
    cell = [ coordinate(params[:x]), coordinate(params[:y]) ]
    { aim: (cell unless cell.any?(&:nil?)), direction: params[:direction] }
  end
end
