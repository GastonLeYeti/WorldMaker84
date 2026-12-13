# Lookbook catalogue of the dice components. The roll answers are doubles of
# the server: the previews never reach it.
module ReactIslands
  # @logical_path Île React/Dés
  class DicePreview < ViewComponent::Preview
    include Mounting

    # @label Composition, vide
    def composer_empty
      controls({})
    end

    # @label Composition, lancer mixte
    def composer_mixed
      controls({ d20: 1, d6: 2 })
    end

    # @label Composition, plafond de 10 dés atteint
    def composer_full
      controls({ d20: 1, d8: 3, d6: 4, d4: 2 })
    end

    # @label Avantage, mode Normal (type masqué)
    def advantage_normal
      controls({ d20: 1, d6: 2 }, advantage: true)
    end

    # @label Avantage sur le d20
    def advantage_on_d20
      controls({ d20: 1, d6: 2 }, advantage: true, mode: "advantage")
    end

    # @label Désavantage sur le d6 (le d20 reste à part)
    def disadvantage_on_d6
      controls({ d20: 1, d6: 2 }, advantage: true, mode: "disadvantage", adv_type: "d6")
    end

    # @label Avantage, aucun dé
    def advantage_without_dice
      controls({}, advantage: true)
    end

    # @label Avantage, plus de place (10 dés)
    def advantage_without_room
      controls({ d6: 10 }, advantage: true)
    end

    # @label Modificateur positif
    def modifier_positive
      mount("dice-modifier", { initial: 2, labels: labels })
    end

    # @label Modificateur négatif
    def modifier_negative
      mount("dice-modifier", { initial: -1, labels: labels })
    end

    # @label Résultat, lancer simple
    def readout_normal
      readout(DiceSamples.normal)
    end

    # @label Résultat, avantage (dé écarté barré)
    def readout_advantage
      readout(DiceSamples.advantage)
    end

    # @label Résultat, désavantage
    def readout_disadvantage
      readout(DiceSamples.disadvantage)
    end

    # @label Résultat, réussite critique
    def readout_critical_success
      readout(DiceSamples.critical_success)
    end

    # @label Résultat, échec critique
    def readout_critical_failure
      readout(DiceSamples.critical_failure)
    end

    # @label Résultat, Touché (Défense fournie)
    def readout_hit
      readout(DiceSamples.hit)
    end

    # @label Résultat, Raté (Défense fournie)
    def readout_miss
      readout(DiceSamples.miss)
    end

    # @label Résultat, vide
    def readout_empty
      mount("dice-readout", { result: nil, labels: labels })
    end

    # @label Lancer physique
    def physical_entry
      mount("dice-physical-entry", { types: %w[d20 d6 d6], labels: labels })
    end

    # @label Lancer physique, plus de 10 dés refusé
    def physical_entry_too_many
      mount("dice-physical-entry", { types: Array.new(11, "d6"), labels: labels })
    end

    # @label Historique
    def history
      mount("dice-history", { entries: DiceSamples.history, labels: labels })
    end

    # @label Historique, vide
    def history_empty
      mount("dice-history", { entries: [], labels: labels })
    end

    # @label Historique, grands caractères (TV)
    def history_tv
      mount("dice-history", { entries: DiceSamples.history, labels: labels, size: "tv" })
    end

    # @label Dés des joueurs
    def player_key
      mount("dice-key", { players: DiceSamples.players, labels: labels })
    end

    # @label Dés des joueurs, aucun joueur
    def player_key_empty
      mount("dice-key", { players: [], labels: labels })
    end

    # @label Son, coupé par défaut
    def sound_toggle
      mount("dice-sound", { labels: labels })
    end

    # @label Apparence, défaut (accent, mat)
    def style_editor
      mount("dice-style-editor", { labels: labels })
    end

    # @label Apparence, verre bleu nuit
    def style_editor_glass
      mount("dice-style-editor", { initial: { color: "midnight", finish: "verre" }, labels: labels })
    end

    # @label Table 3D, lancer mixte de 10 dés
    def tray_ten_dice
      tray([ DiceSamples.ten_dice ])
    end

    # @label Table 3D, avantage sur le d20 (dé écarté estompé)
    def tray_advantage
      tray([ DiceSamples.advantage, DiceSamples.disadvantage ])
    end

    # @label Table 3D, avantage et dix dés
    def tray_advantage_ten_dice
      tray([ DiceSamples.ten_dice_advantage ])
    end

    # @label Table 3D, quatre finitions
    def tray_finishes
      tray([ DiceSamples.finishes ])
    end

    # @label Table 3D, critique naturel
    def tray_critical
      tray([ DiceSamples.critical_success, DiceSamples.critical_failure ])
    end

    # @label Table 3D, mouvement réduit (résultat direct)
    def tray_reduced_motion
      tray([ DiceSamples.advantage ], instant: true)
    end

    # @label Table 3D, sans WebGL (valeurs en 2D)
    def tray_plain
      tray([ DiceSamples.advantage ], plain: true)
    end

    # @label Fenêtre des dés, complète
    def popup
      mount("dice-popup", { labels: labels, players: DiceSamples.players, history: DiceSamples.history, modifierBounds: { min: -10, max: 10 } })
    end

    # @label Fenêtre des dés, ouverte (lancer virtuel)
    def popup_open
      mount("dice-popup", { labels: labels, players: DiceSamples.players, history: DiceSamples.history, startOpen: true, modifierBounds: { min: -10, max: 10 } })
    end

    private

    def labels
      DiceSamples.labels
    end

    def controls(counts, advantage: false, mode: "normal", adv_type: "d20")
      mount("dice-controls", { initialCounts: counts, initialMode: mode, initialAdvType: adv_type, withAdvantage: advantage, labels: labels })
    end

    def readout(result)
      mount("dice-readout", { result: result, labels: labels })
    end

    def tray(rolls, **options)
      mount("dice-tray", { rolls: rolls, labels: labels, **options })
    end
  end
end
