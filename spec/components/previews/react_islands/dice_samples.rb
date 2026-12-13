module ReactIslands
  # Realistic example data of the dice previews: results as the server sends
  # them (values, dice that do not count, total, critical, verdict). Texts come
  # from config/locales/fr.yml; only names and figures are made up here.
  module DiceSamples
    MAT = { color: "accent", finish: "mat" }.freeze

    module_function

    def labels
      I18n.t("library_dice").to_h
    end

    # One die of a result: type, value, whether it counts.
    def die(type, value, dropped: false, style: MAT)
      { type: type, value: value, dropped: dropped }.merge(style)
    end

    # A result: the dice, the modifier and what the server decided.
    def result(dice, modifier: 0, critical: nil, mode: "normal", adv_type: "d20", defense: nil, verdict: nil, who: "Maëlle", seed: 4242, id: nil)
      total = dice.sum { |d| d[:dropped] ? 0 : d[:value] } + modifier
      base = { id: id || "r#{seed}", seed: seed, who: who, dice: dice, modifier: modifier, total: total, critical: critical, mode: mode, advType: adv_type }
      base.merge(defense ? { defense: defense, verdict: verdict } : {}).compact
    end

    def normal
      result([ die("d20", 14) ], modifier: 2)
    end

    def advantage
      result([ die("d20", 17), die("d20", 6, dropped: true), die("d6", 4), die("d6", 2) ], modifier: 2, mode: "advantage", seed: 77)
    end

    def disadvantage
      result([ die("d20", 9, dropped: true), die("d20", 5), die("d6", 3) ], modifier: -1, mode: "disadvantage", seed: 91)
    end

    def critical_success
      result([ die("d20", 20) ], modifier: 3, critical: "success", seed: 12)
    end

    def critical_failure
      result([ die("d20", 1) ], modifier: 3, critical: "failure", seed: 13)
    end

    def hit
      result([ die("d20", 15) ], modifier: 2, defense: 14, verdict: "hit", seed: 21)
    end

    def miss
      result([ die("d20", 8) ], modifier: 2, defense: 14, verdict: "miss", seed: 22)
    end

    # Ten dice of every type.
    def ten_dice
      types = %w[d20 d12 d10 d8 d6 d6 d4 d4 d10 d20]
      values = [ 17, 9, 4, 6, 3, 5, 2, 4, 10, 12 ]
      result(types.zip(values).map { |t, v| die(t, v) }, modifier: 1, seed: 31)
    end

    # Ten dice with an advantage on the d20: the tenth die is the second roll.
    def ten_dice_advantage
      types = %w[d20 d20 d12 d10 d8 d6 d6 d4 d4 d10]
      values = [ 8, 17, 9, 4, 6, 3, 5, 2, 4, 10 ]
      dice = types.zip(values).each_with_index.map { |(t, v), i| die(t, v, dropped: i.zero?) }
      result(dice, modifier: 0, mode: "advantage", seed: 55)
    end

    # Four dice, one finish each.
    def finishes
      styles = [ { color: "forest", finish: "mat" }, { color: "midnight", finish: "verre" }, { color: "amber", finish: "metal" }, { color: "violet", finish: "nacre" } ]
      dice = %w[d20 d12 d8 d6].zip([ 18, 7, 5, 2 ], styles).map { |t, v, s| die(t, v, style: s) }
      result(dice, seed: 63)
    end

    def history
      [
        { id: "h3", who: "Oren", kind: "virtual", result: critical_success },
        { id: "h2", who: "Maëlle", kind: "physical", result: advantage },
        { id: "h1", who: "Selka", kind: "virtual", result: result([ die("d20", 11), die("d4", 3) ], seed: 5, who: "Selka", id: "h1r") }
      ]
    end

    def players
      [
        { id: 1, name: "Maëlle", color: "accent", finish: "mat", you: true, online: true },
        { id: 2, name: "Oren", color: "forest", finish: "verre", online: true },
        { id: 3, name: "Selka", color: "amber", finish: "metal", online: false },
        { id: 4, name: "Brann", color: "violet", finish: "nacre", online: true }
      ]
    end
  end
end
