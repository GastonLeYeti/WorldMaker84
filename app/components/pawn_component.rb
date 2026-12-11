# Pawn of the map drawn as SVG: a shape and an initial, never the colour alone
# (disc = player, diamond = NPC, hexagon = hostile; dashed = offline, dashed
# moon blue = hidden from the players, game master view only). The outlines
# come from app/frontend/lib/pawn_shapes.json, the file the map canvas of the
# React island reads too: one source for every drawing of a pawn.
#
# Decorative unless a +label+ is given (then role="img" with that name). Nested
# <svg>, so it also fits inside another SVG at (+x+, +y+).
class PawnComponent < ViewComponent::Base
  SHAPES = JSON.parse(Rails.root.join("app/frontend/lib/pawn_shapes.json").read).freeze
  STATES = %i[present offline secret].freeze
  HALF = 24

  def initialize(kind: :player, initial: nil, state: :present, label: nil, size: 48, x: nil, y: nil, **html_options)
    raise ArgumentError, "unknown pawn kind #{kind.inspect}" unless SHAPES.key?(kind.to_s)
    raise ArgumentError, "unknown pawn state #{state.inspect}" unless STATES.include?(state)

    @kind = kind.to_s
    @initial = initial.to_s[0, 1].upcase.presence
    @state = state
    @label = label
    @size = size
    @position = { x: x, y: y }.compact
    @extra_class = html_options.delete(:class)
    @html_options = html_options
    super()
  end

  def call
    tag.svg(class: classes, viewBox: "#{-HALF} #{-HALF} #{HALF * 2} #{HALF * 2}", width: @size, height: @size, **@position, **a11y, **@html_options) do
      safe_join([ body, initial ].compact)
    end
  end

  private

  def classes
    class_names("ds-pawn", "ds-pawn--#{@kind}", "ds-pawn--#{@state}": @state != :present, @extra_class => @extra_class.present?)
  end

  def a11y
    @label ? { role: "img", "aria-label": @label } : { "aria-hidden": "true", focusable: "false" }
  end

  # Radius 20 in a 48 unit box: room for the outline stroke.
  def body
    shape = SHAPES.fetch(@kind)
    return tag.circle(cx: 0, cy: 0, r: 20, class: "ds-pawn__body") if shape["type"] == "circle"

    points = shape["points"].map { |px, py| "#{(px * 20).round(2)},#{(py * 20).round(2)}" }.join(" ")
    tag.polygon(points: points, class: "ds-pawn__body")
  end

  def initial
    tag.text(@initial, x: 0, y: 0, class: "ds-pawn__initial") if @initial
  end
end
