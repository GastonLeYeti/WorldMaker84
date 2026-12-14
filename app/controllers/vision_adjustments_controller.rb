# Manual adjustment of the vision of a character, by the game master of
# its party. Mutation over HTTP with CSRF; the character is looked up through
# the policy scope AND inside the party of the URL (404 otherwise), and
# CharacterPolicy#adjust_vision? reserves the action to the game master. The
# adjustment is the only attribute read from the request; it adds to the
# automatic computation. The answer is the breakdown of the game master; the
# table and the screen only get the new fog.
class VisionAdjustmentsController < ApplicationController
  include PartyScoped

  INTEGER_FORMAT = /\A[+-]?\d+\z/

  # PATCH /parties/:party_id/characters/:id/vision_adjustment  { vision_adjustment: -10..10 }
  def update
    character = policy_scope(Character).where(party_id: party.id).find(params[:id])
    authorize character, :adjust_vision?
    value = parsed_adjustment
    return render_invalid if value.nil? || !character.update(vision_adjustment: value)

    PartyVision.recompute_party(party.id)
    render json: { vision: GmProjection.vision_entry(character) }
  end

  private

  # The integer sent as a JSON integer or a string of digits, nil otherwise.
  def parsed_adjustment
    raw = params[:vision_adjustment]
    return raw if raw.is_a?(Integer)

    Integer(raw, 10) if raw.is_a?(String) && raw.match?(INTEGER_FORMAT)
  end

  def render_invalid
    render json: { errors: [ "vision_adjustment : #{I18n.t('errors.messages.inclusion')}" ] },
           status: :unprocessable_content
  end
end
