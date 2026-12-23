# Damage or healing applied by the game master: only the kind of change and
# its amount are read from the request, never a value; the result is bounded
# to 0..max by Rules::HitPoints on the locked row, and the state is computed by
# the server. During a combat the game master gets his projection again; the
# table and the screen, whose order does not change, get nothing.
module HitPointChanges
  extend ActiveSupport::Concern
  include CombatResponses

  CHANGES = { "damage" => -1, "heal" => 1 }.freeze

  private

  # Applies the change to +record+ (Character or CreatureToken) and answers.
  def apply_hit_point_change(record)
    sign = CHANGES[params[:change].to_s]
    amount = positive_integer(params[:amount])
    return render_errors(I18n.t("combats.errors.invalid_hit_point_change")) if sign.nil? || amount.nil?

    current, max = record.with_lock { write_hit_points(record, sign * amount) }
    yield if block_given?
    CombatBroadcast.game_master_only(party) if Combat.active_for(party)
    render json: { hit_points: GmProjection.hit_points(current, max) }
  end

  def write_hit_points(record, delta)
    max = record.max_hit_points
    current = record.is_a?(Character) ? record.current_hit_points : record.current_hit_points_bounded
    value = Rules::HitPoints.apply(current: current, max: max, delta: delta)
    record.update_columns(current_hit_points: value, updated_at: Time.current)
    [ value, max ]
  end
end
