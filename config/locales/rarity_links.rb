# Every referential that grades its content reads the labels of the shared
# rarity scale (`rarities.<key>` in fr.yml); the model-specific keys of the
# Rails enum convention are symbol links to it, so the list is written once.
{
  fr: {
    activerecord: {
      attributes: {
        "armory/rarity": Rarity::KEYS.index_with { |key| :"rarities.#{key}" },
        "creature/rarity": Rarity::KEYS.index_with { |key| :"rarities.#{key}" }
      }
    }
  }
}
