module ReactIslands
  # Example data of the table and combat previews. Texts of the interface come
  # from config/locales/fr.yml (library_combat); names and figures are made up.
  module CombatSamples
    module_function

    def labels(key)
      I18n.t("library_combat.#{key}").to_h
    end

    # Turn order of round 2: Nessa plays now, Braise and Kaelen tie perfectly.
    def participants
      [
        participant(1, "Nessa", "player", 19, hp: [ 16, 20 ], current: true),
        participant(2, "Goule", "hostile", 15, hp: [ 9, 18, "wounded" ]),
        participant(3, "Braise", "player", 12, hp: [ 4, 22, "critical" ], tie: "t1"),
        participant(4, "Kaelen", "player", 12, hp: [ 20, 20 ], tie: "t1"),
        participant(5, "Orhil", "npc", 6, hp: [ 0, 14, "down" ])
      ]
    end

    def participant(id, name, kind, initiative, hp: nil, current: false, tie: nil)
      entry = { id: id, name: name, kind: kind, initiative: initiative, current: current, tie: tie }.compact
      entry[:hp] = { current: hp[0], max: hp[1], state: hp[2] } if hp
      entry
    end

    # The same order for the players: no hit points at all.
    def participants_without_hp
      participants.map { |entry| entry.except(:hp) }
    end

    def actions
      [
        { id: 1, name: "Arc long", rangeType: "targeted", range: 8, formula: "1d20 + 4" },
        { id: 2, name: "Boule de feu", rangeType: "area", range: 6, formula: "1d20 + 2" },
        { id: 3, name: "Dague", rangeType: "targeted", range: 1, formula: "1d20 + 3" }
      ]
    end

    def target(overrides = {})
      { name: "Goule", kind: "hostile", distance: 4, mode: "targeted", visible: true }.merge(overrides)
    end
  end
end
