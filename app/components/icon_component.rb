# Inline stroke SVG icon (never an emoji). Decorative: the accessible name
# always comes from the control that holds it.
class IconComponent < ViewComponent::Base
  PATHS = {
    plus: [ "M12 5v14", "M5 12h14" ],
    minus: [ "M5 12h14" ],
    close: [ "M6 6l12 12", "M18 6L6 18" ],
    check: [ "M5 12.5l4.5 4.5L19 7.5" ],
    lock: [ "M7 11V8a5 5 0 0 1 10 0v3", "M5 11h14v9H5z" ],
    copy: [ "M11.4 9h6.2A2.4 2.4 0 0 1 20 11.4v7.2a2.4 2.4 0 0 1-2.4 2.4h-6.2A2.4 2.4 0 0 1 9 18.6v-7.2A2.4 2.4 0 0 1 11.4 9Z",
            "M15.4 5H6.4A1.4 1.4 0 0 0 5 6.4v9" ],
    pencil: [ "M4 20h4L19 9l-4-4L4 16z" ],
    eye: [ "M2.4 12s3.5-6.4 9.6-6.4S21.6 12 21.6 12s-3.5 6.4-9.6 6.4S2.4 12 2.4 12Z", "M12 14.6a2.6 2.6 0 1 0 0-5.2 2.6 2.6 0 0 0 0 5.2Z" ],
    eye_off: [ "M2.4 12s3.5-6.4 9.6-6.4S21.6 12 21.6 12s-3.5 6.4-9.6 6.4S2.4 12 2.4 12Z", "M12 14.6a2.6 2.6 0 1 0 0-5.2 2.6 2.6 0 0 0 0 5.2Z", "M4 4l16 16" ],
    arrow_right: [ "M5 12h13", "M12.4 6.4l5.6 5.6-5.6 5.6" ],
    arrow_left: [ "M19 12H6", "M11.6 6.4L6 12l5.6 5.6" ],
    chevron_right: [ "M9.4 6l6 6-6 6" ],
    alert: [ "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18Z", "M12 8v5", "M12 16.5v.01" ],
    # Tab rail glyphs (one per entry of TabRegistry).
    map: [ "M9 4 3 6.2v13.6L9 17.6l6 2.2 6-2.2V4l-6 2.2Z", "M9 4v13.6", "M15 6.2v13.6" ],
    swords: [ "M4.6 4.4 14.6 14.4", "M19.4 4.4 9.4 14.4", "m13.4 16.1 1.3 1.3a2 2 0 0 0 2.8-2.8l-1.3-1.3",
              "m10.6 16.1-1.3 1.3a2 2 0 0 1-2.8-2.8l1.3-1.3" ],
    sheets: [ "M12 10.4a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z", "M6.2 18.2c0-3 2.6-4.8 5.8-4.8s5.8 1.8 5.8 4.8", "M3.6 21.4h16.8" ],
    person: [ "M12 11a3.2 3.2 0 1 0 0-6.4 3.2 3.2 0 0 0 0 6.4Z", "M5.2 19.8c0-3.4 3-5.5 6.8-5.5s6.8 2.1 6.8 5.5" ],
    people: [ "M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z", "M2.4 19.6c0-3.1 2.9-5 6.6-5s6.6 1.9 6.6 5", "M16.4 5.7a3 3 0 0 1 0 5.6",
              "M17.8 14.9c2.3.6 3.8 2.3 3.8 4.7" ],
    book: [ "M12 7.3C10.4 5.9 8 5.3 4.2 5.3v12.5c3.8 0 6.2.6 7.8 2 1.6-1.4 4-2 7.8-2V5.3c-3.8 0-6.2.6-7.8 2Z", "M12 7.3v14.5" ],
    dice: [ "M12 2.6 20.4 7.3v9.4L12 21.4 3.6 16.7V7.3Z", "M12 7.6 16.4 14.8H7.6Z" ],
    weapon: [ "M20 4.2 11 13.2", "M20 4.2h-4.6", "M20 4.2v4.6", "m10.6 12.8-5.2 5.2 1.6 1.6 5.2-5.2", "m7.6 15.8 2.9 2.9" ],
    globe: [ "M12 21.4a9.4 9.4 0 1 0 0-18.8 9.4 9.4 0 0 0 0 18.8Z", "M2.7 12h18.6",
             "M12 2.6c2.6 2.6 4 5.9 4 9.4s-1.4 6.8-4 9.4c-2.6-2.6-4-5.9-4-9.4s1.4-6.8 4-9.4Z" ],
    tv: [ "M3.6 5.6h16.8v10.8H3.6Z", "M8.4 20.4h7.2", "M12 16.4v4" ],
    calendar: [ "M5.6 5.6h12.8A2 2 0 0 1 20.4 7.6v11a2 2 0 0 1-2 2H5.6a2 2 0 0 1-2-2v-11a2 2 0 0 1 2-2Z", "M3.6 10.4h16.8", "M8 3.6v3.6", "M16 3.6v3.6" ],
    refresh: [ "M19.6 11.2A7.6 7.6 0 1 0 17.4 16.6", "M19.8 4.8v6.4h-6.4" ],
    bookmark: [ "M6.2 3.2v17.6L12 17.4l5.8 3.4V3.2Z", "M6.2 8.6h11.6" ],
    # Rarity glyphs: one distinct shape per level, so the hue never stands alone.
    rarity_common: [ "M12 6.5a5.5 5.5 0 1 0 0 11 5.5 5.5 0 0 0 0-11Z" ],
    rarity_uncommon: [ "M12 4.6 19.6 18.6H4.4Z" ],
    rarity_rare: [ "M12 3.2 19.4 12 12 20.8 4.6 12Z" ],
    rarity_epic: [ "M12 3 19.8 7.5v9L12 21l-7.8-4.5v-9Z" ],
    rarity_legendary: [ "M12 3.4l2.6 5.6 6.1.8-4.5 4.2 1.1 6-5.3-3-5.3 3 1.1-6L3.3 9.8l6.1-.8Z" ]
  }.freeze

  def initialize(name:)
    raise ArgumentError, "unknown icon #{name.inspect}" unless PATHS.key?(name)

    @name = name
    super()
  end

  def call
    tag.svg(class: "ds-icon", viewBox: "0 0 24 24", fill: "none", stroke: "currentColor",
            "stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round",
            "aria-hidden": "true", focusable: "false") do
      safe_join(PATHS.fetch(@name).map { |path| tag.path(d: path) })
    end
  end
end
