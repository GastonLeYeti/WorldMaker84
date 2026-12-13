# Lookbook catalogue of the TV screen bands, the game master's link panel and
# the answer to a session. The TV only reads: no hit points, no state, no
# Defense, no control. The cable and the server are doubles.
module ReactIslands
  # @logical_path Île React/TV et présence
  class TvPresencePreview < ViewComponent::Preview
    include Mounting

    # @label En-tête, exploration
    def header_exploration
      mount_on_scene("tv-header", header_props("exploration"))
    end

    # @label En-tête, combat
    def header_combat
      mount_on_scene("tv-header", header_props("combat"))
    end

    # @label Bande d'initiative (noms seulement, PV et états écartés)
    def initiative_band
      mount_on_scene("tv-initiative-band", { round: 2, participants: CombatSamples.participants, labels: CombatSamples.labels(:initiative_order) })
    end

    # @label Bande d'initiative, vide
    def initiative_band_empty
      mount_on_scene("tv-initiative-band", { round: 1, participants: [], labels: CombatSamples.labels(:initiative_order) })
    end

    # @label Bande des jets (total, jamais la Défense ni le verdict)
    def roll_band
      mount_on_scene("tv-roll-band", { entries: with_defense(DiceSamples.history), labels: DiceSamples.labels })
    end

    # @label Bande des jets, vide
    def roll_band_empty
      mount_on_scene("tv-roll-band", { entries: [], labels: DiceSamples.labels })
    end

    # @label Bandeau, fin du mode TV dans 1 h
    def expiry_ending_soon
      mount_on_scene("tv-expiry-banner", { kind: "ending_soon", labels: expiry_labels })
    end

    # @label Bandeau, lien introuvable ou expiré
    def expiry_not_found
      mount_on_scene("tv-expiry-banner", { kind: "not_found", labels: expiry_labels })
    end

    # @label Lien TV, coupé
    def link_cut
      mount("tv-link-panel", link_props(%w[cut confirm]), routes: [ link_route(active: true), samples.route(link_path, method: "DELETE") ])
    end

    # @label Lien TV, actif
    def link_active
      mount("tv-link-panel", link_props(%w[open]), routes: [ link_route(active: false), open_route ])
    end

    # @label Lien TV, copié
    def link_copied
      mount("tv-link-panel", link_props(%w[open copy]), routes: [ link_route(active: false), open_route ])
    end

    # @label Lien TV, expire bientôt (alerte 11 h)
    def link_ending_soon
      mount("tv-link-panel", link_props(%w[open]), cable: [ { event: "tv_ending_soon", extendable: true } ], routes: [ link_route(active: false), open_route ])
    end

    # @label Réponse à la séance, sans réponse
    def response_none
      mount("presence-response", response_props(nil))
    end

    # @label Réponse à la séance, répondu « Oui »
    def response_yes
      mount("presence-response", response_props("present"))
    end

    # @label Réponse à la séance, répondu « Peut-être »
    def response_maybe
      mount("presence-response", response_props("maybe"))
    end

    private

    def header_props(mode)
      { partyName: "Les Cendres de Valmorne", mode: mode, labels: I18n.t("library_tv.header").to_h }
    end

    def expiry_labels
      I18n.t("library_tv.expiry").to_h
    end

    # The server sends no Defense to the TV; the band drops it anyway.
    def with_defense(entries)
      entries.map { |entry| entry.merge(result: entry[:result].merge(defense: 15, verdict: "hit")) }
    end

    def response_props(current)
      { initial: current, counts: { present: 3, absent: 1, maybe: 1, no_response: 1 }, labels: I18n.t("library_tv.presence_response").to_h }
    end

    def link_path
      "/parties/#{Samples::PARTY_ID}/tv_link"
    end

    def link_route(active:)
      body = active ? { active: true, expires_at: 3.hours.from_now.utc.iso8601 } : { active: false }
      samples.route(link_path, body: body)
    end

    def open_route
      body = { url: "https://worldmaker84.example/tv/20261213-les-cendres-Ab12Cd34Ef56Gh78", expires_at: 12.hours.from_now.utc.iso8601 }
      samples.route(link_path, method: "POST", body: body)
    end

    # +steps+: the controls pressed in the preview to reach the state.
    def link_props(steps)
      { partyId: Samples::PARTY_ID, labels: samples.tv_mode_labels, steps: steps }
    end
  end
end
