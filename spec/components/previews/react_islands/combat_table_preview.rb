# Lookbook catalogue of the combat table components: initiative order, action
# economy, movement, targets and the action picker. Shown on the scene, as in
# the HUD of the table.
module ReactIslands
  # @logical_path Île React
  class CombatTablePreview < ViewComponent::Preview
    include Mounting

    # @label Ordre d'initiative, vue du MJ (PV, égalité)
    def initiative_order_game_master
      mount_on_scene("initiative-order", { round: 2, participants: samples_c.participants, showHp: true, labels: samples_c.labels(:initiative_order) })
    end

    # @label Ordre d'initiative, vue des joueurs (sans PV)
    def initiative_order_player
      mount_on_scene("initiative-order", { round: 2, participants: samples_c.participants_without_hp, labels: samples_c.labels(:initiative_order) })
    end

    # @label Ordre d'initiative, grands caractères (TV)
    def initiative_order_tv
      mount_on_scene("initiative-order", { round: 2, participants: samples_c.participants_without_hp.map { |p| p.except(:tie) }, size: "tv", labels: samples_c.labels(:initiative_order) })
    end

    # @label Ordre d'initiative, vide
    def initiative_order_empty
      mount_on_scene("initiative-order", { round: 1, participants: [], labels: samples_c.labels(:initiative_order) })
    end

    # @label Économie d'actions, tout disponible
    def action_economy_available
      mount_on_scene("action-economy", { available: { action: true, bonus: true, reaction: true }, labels: samples_c.labels(:action_economy) })
    end

    # @label Économie d'actions, action utilisée
    def action_economy_partial
      mount_on_scene("action-economy", { available: { action: false, bonus: true, reaction: true }, labels: samples_c.labels(:action_economy) })
    end

    # @label Économie d'actions, tout utilisé
    def action_economy_spent
      mount_on_scene("action-economy", { available: { action: false, bonus: false, reaction: false }, labels: samples_c.labels(:action_economy) })
    end

    # @label Déplacement, 2 / 6 cases
    def movement_meter_partial
      mount_on_scene("movement-meter", { remaining: 2, total: 6, labels: samples_c.labels(:movement_meter) })
    end

    # @label Déplacement, 6 / 6 cases
    def movement_meter_full
      mount_on_scene("movement-meter", { remaining: 6, total: 6, labels: samples_c.labels(:movement_meter) })
    end

    # @label Déplacement, épuisé
    def movement_meter_exhausted
      mount_on_scene("movement-meter", { remaining: 0, total: 6, labels: samples_c.labels(:movement_meter) })
    end

    # @label Cible ciblée
    def target_card_targeted
      mount_on_scene("target-card", { target: samples_c.target(defense: 14, hp: { current: 9, max: 18 }), labels: samples_c.labels(:target_card) })
    end

    # @label Cible en zone
    def target_card_area
      mount_on_scene("target-card", { target: samples_c.target(mode: "area", distance: 1), labels: samples_c.labels(:target_card) })
    end

    # @label Cible hors de vue
    def target_card_out_of_sight
      mount_on_scene("target-card", { target: samples_c.target(visible: false, distance: 7), labels: samples_c.labels(:target_card) })
    end

    # @label Cible choisie
    def target_card_selected
      mount_on_scene("target-card", { target: samples_c.target, selected: true, labels: samples_c.labels(:target_card) })
    end

    # @label Cible secrète (MJ)
    def target_card_secret
      mount_on_scene("target-card", { target: samples_c.target(name: "Ombre", kind: "npc", secret: true), secretLabels: samples_c.labels(:secret_badge), labels: samples_c.labels(:target_card) })
    end

    # @label Choix d'action, une sélectionnée
    def action_picker
      mount_on_scene("action-picker", { actions: samples_c.actions, selectedId: 1, labels: samples_c.labels(:action_picker) })
    end

    # @label Choix d'action, aucune cible à portée
    def action_picker_unavailable
      reason = samples_c.labels(:action_picker)[:none_in_range]
      actions = samples_c.actions.map { |action| action[:rangeType] == "targeted" ? action.merge(unavailableReason: reason) : action }
      mount_on_scene("action-picker", { actions: actions, labels: samples_c.labels(:action_picker) })
    end

    # @label Choix d'action, vide
    def action_picker_empty
      mount_on_scene("action-picker", { actions: [], labels: samples_c.labels(:action_picker) })
    end

    private

    def samples_c
      CombatSamples
    end
  end
end
