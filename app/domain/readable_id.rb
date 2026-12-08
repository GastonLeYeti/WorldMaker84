# Pure-Ruby rules for the readable account identifier "#XYZ-1234": the first two
# letters of the pseudo, its last letter, then four random digits.
#
# The draw uses Ruby's global generator (Kernel#rand) so that tests can seed it
# with Kernel.srand.
module ReadableId
  FORMAT = /\A#[A-Z]{3}-[0-9]{4}\z/
  FILLER = "X".freeze
  DIGITS = 4

  module_function

  # Builds a candidate identifier for a pseudo, e.g. "Gaston" -> "#GAN-0420".
  def build(pseudo, random: Kernel)
    "#%s-%0#{DIGITS}d" % [ prefix(pseudo), random.rand(10**DIGITS) ]
  end

  # The three-letter prefix: first two letters + last letter of the pseudo,
  # missing letters replaced by FILLER ("A" -> "AXA", "42" -> "XXX").
  def prefix(pseudo)
    letters = letters_of(pseudo)
    last = letters.empty? ? FILLER : letters[-1]
    letters.ljust(2, FILLER)[0, 2] + last
  end

  # Only the A-Z letters of the pseudo, upper-cased, accents folded to their
  # base letter. Digits, spaces, punctuation, emoji and other scripts are dropped.
  def letters_of(pseudo)
    pseudo.to_s.unicode_normalize(:nfd).upcase.gsub(/[^A-Z]/, "")
  end
end
