# Lookbook catalogue of the TV mode: the game master's block and the public
# screen. The cable and the server are doubles.
module ReactIslands
  # @logical_path Île React
  class TvPreview < ViewComponent::Preview
    include Mounting

    # @label Bloc MJ, mode TV inactif
    def block_inactive
      mount("tv-mode", block_props, routes: [ link_route(active: false) ])
    end

    # @label Bloc MJ, mode TV actif
    def block_active
      mount("tv-mode", block_props, routes: [ link_route(active: true) ])
    end

    # @label Bloc MJ, fin prochaine (proposition de prolonger)
    def block_ending_soon
      mount("tv-mode", block_props, cable: [ { event: "tv_ending_soon", extendable: true } ], routes: [ link_route(active: true) ])
    end

    # @label Bloc MJ, chargement
    def block_loading
      mount("tv-mode", block_props, routes: [ samples.route(link_path, pending: true) ])
    end

    # @label Bloc MJ, erreur de lecture
    def block_error
      mount("tv-mode", block_props, routes: [ samples.route(link_path, status: 500) ])
    end

    # @label Écran public, en attente
    def screen_waiting
      mount_on_scene("tv-screen", screen_props)
    end

    # @label Écran public, fin prochaine
    def screen_ending_soon
      mount_on_scene("tv-screen", screen_props, cable: [ { event: "tv_ending_soon" } ])
    end

    private

    def link_path
      "/parties/#{Samples::PARTY_ID}/tv_link"
    end

    def link_route(active:)
      body = active ? { active: true, expires_at: 3.hours.from_now.utc.iso8601 } : { active: false }
      samples.route(link_path, body: body)
    end

    def block_props
      { partyId: Samples::PARTY_ID, labels: samples.tv_mode_labels }
    end

    def screen_props
      { partyId: Samples::PARTY_ID, labels: screen_labels }
    end

    def screen_labels
      { ending_soon: I18n.t("tv_screens.ending_soon"), waiting: I18n.t("tv_screens.waiting"),
        stage: I18n.t("tv_screens.stage"), header: I18n.t("library_tv.header").to_h, dice: I18n.t("library_dice").to_h }
    end
  end
end
