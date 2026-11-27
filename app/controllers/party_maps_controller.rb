# Saving of the principal map of a party by its game master: either a draw
# (mode "generated": the cells are generated again on the server from the
# settings and the seed, never read from the request) or an empty grid (mode
# "empty": no wall, no city). One principal map per party. Party loaded through
# the PartyPolicy scope (404 outside the table), MapStatePolicy: game master only.
class PartyMapsController < ApplicationController
  include PartyScoped

  MODES = %w[generated empty].freeze

  # POST /parties/:party_id/map
  def create
    map = MapState.new(party: party)
    authorize map, :create?
    return render_errors([ I18n.t("parties.map.errors.mode") ], :unprocessable_content) unless MODES.include?(params[:mode])
    return render_errors([ I18n.t("parties.map.errors.already_exists") ], :conflict) if party_scoped(MapState).exists?

    settings = build_settings
    return render_errors(settings.errors, :unprocessable_content, settings.field_errors) unless settings.valid?

    save(map, settings)
  end

  private

  def build_settings
    settings = MapSettings.new(params, seed_required: true)
    params[:mode] == "generated" ? settings.with_generation : settings
  end

  def save(map, settings)
    map.assign_attributes(width: settings.width, height: settings.height, **grid_for(settings))
    if save_with_pawns(map)
      render json: { width: map.width, height: map.height, cells: map.cells, start_points: map.start_points }, status: :created
    else
      render_errors(map.errors.full_messages, :unprocessable_content)
    end
  rescue ActiveRecord::RecordInvalid => e
    render_errors(e.record.errors.full_messages, :unprocessable_content)
  rescue ActiveRecord::RecordNotUnique
    render_errors([ I18n.t("parties.map.errors.already_exists") ], :conflict)
  rescue TokenPosition::NoFreeCell
    render_errors([ I18n.t("parties.map.errors.no_free_cell") ], :unprocessable_content)
  end

  # Saves the map and gives a pawn to the sheets without one, all or nothing.
  def save_with_pawns(map)
    ActiveRecord::Base.transaction do
      map.save && TokenPosition.place_missing!(map).then { true }
    end
  end

  def grid_for(settings)
    return { cells: Array.new(settings.height) { Array.new(settings.width, "empty") }, start_points: [] } if params[:mode] == "empty"

    result = MapGen::Generator.call(**settings.generator_arguments)
    { cells: result.cells, start_points: result.start_points }
  end

  def render_errors(messages, status, field_errors = {})
    body = { errors: messages }
    body[:field_errors] = field_errors if field_errors.present?
    render json: body, status: status
  end
end
