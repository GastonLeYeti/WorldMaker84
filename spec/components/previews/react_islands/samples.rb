module ReactIslands
  # Realistic example data of the React previews. Texts of the interface come
  # from config/locales/fr.yml like on any screen; only names and figures are
  # made up here.
  module Samples
    PARTY_ID = 1

    module_function

    # Labels of the map island; the generation screen is the game master's alone.
    def map_labels(role: :gm)
      labels = I18n.t("map_tabs.show.island").to_h
      role == :gm ? labels : labels.except(:generation)
    end

    # A 20 x 12 map with a wall, a river of terrain, a city and a building.
    def map(start_points: true)
      cells = Array.new(12) { Array.new(20, "empty") }
      (0..19).each { |x| cells[0][x] = "wall" }
      (0..19).each { |x| cells[11][x] = "wall" }
      (2..9).each { |y| cells[y][9] = "terrain" }
      [ [ 13, 3 ], [ 14, 3 ], [ 13, 4 ], [ 14, 4 ] ].each { |x, y| cells[y][x] = "city" }
      [ [ 16, 7 ], [ 17, 7 ] ].each { |x, y| cells[y][x] = "building" }
      map = { width: 20, height: 12, cells: cells }
      map[:start_points] = [ [ 2, 5 ], [ 2, 6 ] ] if start_points
      map
    end

    # Pawns of the table; the player owns "Maëlle".
    def tokens(player: false)
      [
        { id: 1, label: "Maëlle", x: 2, y: 5, mine: player },
        { id: 2, label: "Oren", x: 3, y: 6, mine: false },
        { id: 3, label: "Gobelin", x: 12, y: 8, mine: false }
      ]
    end

    # What PartyChannel sends when the subscription is confirmed.
    def initial_state(map: self.map, tokens: self.tokens)
      [ { event: "initial_state", map: map, tokens: tokens } ]
    end

    # Answer of the server to a draw request: a map and its seed.
    def draw
      map.merge(seed: 4_821_907)
    end

    # Upcoming sessions, relative to now so the calendar always shows them.
    def sessions(now: Time.current)
      [
        session(1, now + 2.days, "gm", "Les Ombres de Vaalen", "online", own_status: "present", counts: [ 2, 1, 0, 1 ]),
        session(2, now + 4.days, "player", "La Tour d'Ivoire", "at_gm_home", own_status: "maybe", counts: [ 1, 1, 1, 0 ]),
        session(3, now + 9.days, "player", "Les Marches du Nord", "other", details: "Salle des fêtes", counts: [ 3, 0, 0, 1 ])
      ]
    end

    def session(id, time, role, name, location, details: nil, own_status: nil, counts: [ 0, 0, 0, 0 ])
      present, maybe, absent, none = counts
      {
        id: id, starts_at: time.utc.iso8601, duration_minutes: 180, location: location, location_details: details,
        role: role, own_status: own_status, party: { id: id, name: name },
        counts: { present: present, maybe: maybe, absent: absent, no_response: none },
        members: [
          { readable_id: "GAN-#{id}A", pseudo: "Maëlle", status: "present" },
          { readable_id: "GAN-#{id}B", pseudo: "Oren", status: "maybe" },
          { readable_id: "GAN-#{id}C", pseudo: "Selka", status: nil }
        ]
      }
    end

    def planning_labels
      I18n.t("plannings.show.labels").to_h
    end

    def planning_gm_labels
      I18n.t("plannings.show.gm_labels").to_h
    end

    def next_session_labels
      planning_labels.merge(I18n.t("player_party_tabs.show.next_session.labels").to_h)
    end

    def party_guests_labels
      I18n.t("gm_party_tabs.show.players").to_h
    end

    def tv_mode_labels
      I18n.t("gm_party_tabs.show.tv_mode").to_h
    end

    def route(path, status: 200, body: {}, method: "GET", pending: false)
      { path: path, method: method, status: status, body: body, pending: pending }
    end
  end
end
