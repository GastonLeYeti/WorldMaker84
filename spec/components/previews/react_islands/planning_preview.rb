# Lookbook catalogue of the Planning screen. The server read is a double.
module ReactIslands
  # @logical_path Île React
  class PlanningPreview < ViewComponent::Preview
    include Mounting

    # @label Écran, séances à venir
    def screen
      mount("planning-island", { labels: samples.planning_labels, gmLabels: samples.planning_gm_labels }, routes: [ sessions_route ])
    end

    # @label Écran, aucune séance
    def screen_empty
      mount("planning-island", { labels: samples.planning_labels }, routes: [ samples.route("/planning/sessions", body: { sessions: [] }) ])
    end

    # @label Écran, chargement
    def screen_loading
      mount("planning-island", { labels: samples.planning_labels }, routes: [ samples.route("/planning/sessions", pending: true) ])
    end

    # @label Écran, erreur de lecture
    def screen_error
      mount("planning-island", { labels: samples.planning_labels }, routes: [ samples.route("/planning/sessions", status: 500) ])
    end

    # @label Calendrier du mois
    def calendar
      now = Time.current
      props = { month: { year: now.year, month0: now.month - 1 }, today: now.utc.iso8601, sessions: samples.sessions, labels: samples.planning_labels }
      mount("planning-calendar", props)
    end

    # @label Liste des séances (joueur et MJ)
    def session_list
      mount("planning-session-list", { status: "ready", sessions: samples.sessions, labels: samples.planning_labels, gmLabels: samples.planning_gm_labels })
    end

    # @label Popup du MJ absent (annuler ou garder)
    def cancel_popup
      mount("planning-cancel-popup", { session: samples.sessions.first, labels: samples.planning_gm_labels })
    end

    # @label Liste des séances, vide
    def session_list_empty
      mount("planning-session-list", { status: "ready", sessions: [], labels: samples.planning_labels })
    end

    # @label Liste des séances, erreur
    def session_list_error
      mount("planning-session-list", { status: "error", sessions: [], labels: samples.planning_labels })
    end

    # @label Prochaine séance (onglet Partie du joueur)
    def next_session
      mount("planning-next-session", next_session_props(samples.sessions.second))
    end

    # @label Prochaine séance, aucune à venir
    def next_session_empty
      mount("planning-next-session", next_session_props(nil))
    end

    private

    def next_session_props(session)
      { partyId: samples::PARTY_ID, session: session, gameMaster: "Maëlle", labels: samples.next_session_labels }
    end

    def sessions_route
      samples.route("/planning/sessions", body: { sessions: samples.sessions })
    end
  end
end
