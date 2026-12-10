require "zlib"

# Generated avatar: the initials of the pseudo on a round, tinted background,
# in the manner of Trello's default avatars (docs/comptes-utilisateurs.md,
# "Avatar"). The rendering derives from the pseudo only: no file, no e-mail
# address, no third-party service. It is decorative (`aria-hidden`) because the
# pseudo is always displayed next to it, and it is never interactive.
#
# - Initials: first letter of the first two words of the pseudo (words are
#   separated by spaces, "_", "-" or "."), or the first two letters of a
#   single word. Letters keep their accents; a lone character gives one letter.
# - Tint: one of TONES, picked from a stable checksum of the pseudo.
class AvatarComponent < ViewComponent::Base
  SIZES = %i[md lg].freeze
  TONES = %i[neutral accent success].freeze
  WORD_SEPARATOR = /[\s_.\-]+/
  FALLBACK = "?".freeze

  def initialize(pseudo:, size: :md)
    raise ArgumentError, "unknown size #{size.inspect}" unless SIZES.include?(size)

    @pseudo = pseudo.to_s.strip
    @size = size
    super()
  end

  def call
    tag.span(initials, class: classes, aria: { hidden: true }, data: { avatar: "" })
  end

  # Uppercased initials, at most two grapheme clusters.
  def initials
    words = @pseudo.split(WORD_SEPARATOR).reject(&:empty?)
    letters = words.length > 1 ? words.first(2).map { |word| first_grapheme(word) } : graphemes(words.first).first(2)
    letters.join.upcase.presence || FALLBACK
  end

  # Stable tint of this pseudo; the same pseudo always gets the same tone.
  def tone = TONES[Zlib.crc32(@pseudo.downcase) % TONES.length]

  private

  def classes
    class_names("ds-avatar", "ds-avatar--#{@size}", "ds-avatar--#{tone}")
  end

  def graphemes(text) = text.to_s.each_grapheme_cluster.to_a

  def first_grapheme(text) = graphemes(text).first.to_s
end
