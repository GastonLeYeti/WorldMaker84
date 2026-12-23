# Shared helpers of the combat controllers: strict reading of the request
# values (an integer as a JSON integer or a digit string, a boolean as
# true/false or "true"/"false") and the JSON error answer.
module CombatResponses
  extend ActiveSupport::Concern

  DIGITS = /\A\d{1,9}\z/

  private

  # A strictly positive integer, nil for anything else (0, negative, decimal, text).
  def positive_integer(raw)
    value = raw.is_a?(Integer) ? raw : (Integer(raw, 10) if raw.is_a?(String) && raw.match?(DIGITS))
    value if value&.positive?
  end

  # A non-negative integer coordinate, nil otherwise.
  def coordinate(raw)
    return raw if raw.is_a?(Integer) && raw >= 0

    Integer(raw, 10) if raw.is_a?(String) && raw.match?(DIGITS)
  end

  # true or false, :invalid for any other value.
  def boolean(raw)
    case raw
    when true, "true" then true
    when false, "false" then false
    else :invalid
    end
  end

  def render_errors(messages, status = :unprocessable_content)
    render json: { errors: Array(messages) }, status: status
  end

  # The principal map of the party of the URL (404 without map).
  def party_map = party_scoped(MapState).first!
end
