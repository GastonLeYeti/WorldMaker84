# Display form of a signed integer: "+3", "0" or "−1" (typographic minus).
module SignedNumber
  MINUS = "−".freeze

  module_function

  def call(value)
    return "0" if value.zero?

    value.negative? ? "#{MINUS}#{value.abs}" : "+#{value}"
  end
end
