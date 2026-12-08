# Preview of a map draw for the game master: the cells are computed by
# MapGen::Generator from the settings and the seed (drawn by the server when
# absent), and nothing is written. The party comes from the PartyPolicy scope
# (PartyScoped, 404 outside the table) and MapStatePolicy reserves the action
# to the game master of that party. The answer is an explicit allowlist.
class PartyMapPreviewsController < ApplicationController
  include PartyScoped

  # POST /parties/:party_id/map_preview
  def create
    authorize MapState.new(party: party), :create?
    settings = MapSettings.new(params).with_generation
    unless settings.valid?
      return render json: { errors: settings.errors, field_errors: settings.field_errors }, status: :unprocessable_content
    end


    result = MapGen::Generator.call(**settings.generator_arguments)
    render json: { seed: settings.seed, width: settings.width, height: settings.height, cells: result.cells }
  end
end
