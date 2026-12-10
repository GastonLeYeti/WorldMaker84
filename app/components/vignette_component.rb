# Decorative thumbnail of a world: a few terrain materials of the map palette
# laid on a grid, picked from the seed (the id of the party or of the
# universe). It stands for the map of the party until the server serves a real
# map thumbnail; it never carries information, so it is hidden from assistive
# technologies. The optional `initial` is a decorative letter printed on it.
class VignetteComponent < ViewComponent::Base
  VARIANTS = 6

  def initialize(seed:, initial: nil, **html_options)
    @seed = seed.to_i
    @initial = initial
    @extra_class = html_options.delete(:class)
    @html_options = html_options
    super()
  end

  # World (0 to 5) of a seed: the same everywhere, so a party keeps its face.
  def self.world_of(seed) = seed.to_i % VARIANTS

  def variant = self.class.world_of(@seed)

  def call
    tag.span(@initial, class: class_names("ds-vignette", "ds-world--#{variant}", @extra_class), aria: { hidden: true }, **@html_options)
  end
end
