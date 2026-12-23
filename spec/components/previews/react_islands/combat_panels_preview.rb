# Lookbook catalogue of the combat panels of the table: the game master panel
# (start, order, participant controls), the creatures on the map, the player
# panel and the action boxes. Texts come from config/locales/fr.yml.
module ReactIslands
  # @logical_path Île React
  class CombatPanelsPreview < ViewComponent::Preview
    include Mounting

    # @label Panneau de combat du MJ, avant le combat
    def combat_panel_start
      mount("combat-panel", panel_props(combat: nil))
    end

    # @label Panneau de combat du MJ, combat en cours (égalité, PV)
    def combat_panel_active
      mount("combat-panel", panel_props(combat: gm_combat))
    end

    # @label Créatures sur la carte (MJ)
    def creature_panel
      mount("creature-panel", { partyId: 1, creatures: [ { id: 1, name: "Goule", hit_points: 18 }, { id: 2, name: "Loup des brumes", hit_points: 22 } ],
                                creatureTokens: creature_tokens, pickedCell: nil, labels: island_labels(:creatures),
                                hpLabels: CombatSamples.labels(:initiative_order) })
    end

    # @label Panneau de combat du joueur, son tour
    def player_combat_panel_turn
      mount("player-combat-panel", player_props(current: 1))
    end

    # @label Panneau de combat du joueur, tour d'un autre
    def player_combat_panel_waiting
      mount("player-combat-panel", player_props(current: 2))
    end

    # @label Cases d'actions
    def action_toggles
      mount("action-toggles", { actions: { action: true, bonus_action: false, reaction: false }, labels: combat_labels })
    end

    private

    def island_labels(key) = I18n.t("map_tabs.show.island.#{key}").to_h

    def combat_labels
      island_labels(:combat).merge(initiative_order: CombatSamples.labels(:initiative_order), movement: CombatSamples.labels(:movement_meter))
    end

    def creature_tokens
      [ { id: 1, x: 4, y: 2, label: "Goule 1", hit_points: { current: 9, max: 18, state: "wounded" } },
        { id: 2, x: 6, y: 3, label: "Loup des brumes 1", hit_points: { current: 22, max: 22, state: nil } } ]
    end

    def panel_props(combat:)
      { partyId: 1, combat: combat, labels: combat_labels, creatureTokens: creature_tokens,
        characters: [ { id: 1, name: "Nessa", token_id: 1 }, { id: 2, name: "Braise", token_id: 2 }, { id: 3, name: "Kaelen", token_id: 3 } ],
        tokens: [ { id: 1, x: 0, y: 0, label: "Nessa" }, { id: 2, x: 1, y: 0, label: "Braise" }, { id: 3, x: 2, y: 0, label: "Kaelen" } ] }
    end

    def gm_participant(id, name, initiative, hp, current: false, tied_with: [], character_id: nil, creature_token_id: nil)
      { id: id, name: name, kind: character_id ? "player" : "hostile", initiative: initiative, current: current, tied_with: tied_with,
        character_id: character_id, creature_token_id: creature_token_id,
        hit_points: { current: hp[0], max: hp[1], state: hp[2] },
        actions: { action: current, bonus_action: false, reaction: false }, movement: { used: current ? 2 : 0, max: 6, remaining: current ? 4 : 6 } }
    end

    def gm_combat
      { round: 2, participants: [
        gm_participant(11, "Nessa", 19, [ 16, 20 ], current: true, character_id: 1),
        gm_participant(12, "Goule 1", 15, [ 9, 18, "wounded" ], creature_token_id: 1),
        gm_participant(13, "Braise", 12, [ 4, 22, "critical" ], tied_with: [ 14 ], character_id: 2),
        gm_participant(14, "Kaelen", 12, [ 20, 20 ], tied_with: [ 13 ], character_id: 3)
      ] }
    end

    def player_props(current:)
      { partyId: 1, labels: combat_labels,
        combat: { round: 2, participants: [ { id: 1, name: "Nessa", kind: "player", current: current == 1 },
                                            { id: 2, name: "Goule 1", kind: "hostile", current: current == 2 } ] },
        me: { participant_id: 1, hit_points: { current: 9, max: 20, state: "wounded" },
              actions: { action: true, bonus_action: false, reaction: false }, movement: { used: 2, max: 6, remaining: 4 } } }
    end
  end
end
