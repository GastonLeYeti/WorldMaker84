# Rarity scale shared by every referential that grades its content (Armory,
# Creature...). Keys are stored in English; French labels live in
# config/locales/fr.yml under `rarities.<key>` and are the single source of
# the label -> key conversion used by the seed loader.
module Rarity
  KEYS = %w[common uncommon rare epic legendary].freeze

  # Hash for `enum :rarity, Rarity::ENUM_VALUES, ...`.
  ENUM_VALUES = KEYS.index_with(&:itself).freeze

  # French label of a key.
  def self.label(key) = I18n.t("rarities.#{key}", locale: :fr)

  # Converts a draft label ("peu commun", "Épique"...) into its key, or nil.
  def self.from_label(label)
    wanted = label.to_s.strip.downcase
    KEYS.find { |key| label(key).downcase == wanted }
  end
end
