# Helpers for the acceptance specs of the party channel (Trello k7akW0kn
# "Canal de la partie : abonnement réservé aux membres et état initial de la
# carte filtré selon le rôle").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones, following docs/decisions-stack-technique.md ADR-05):
# - channel `PartyChannel < ApplicationCable::Channel`, subscribed with the
#   parameter `party_id`; receive-only: no action method at all;
# - the subscription is confirmed for the game master and for the players of
#   that party only (role read from PartyMembership); rejected, with no stream
#   and nothing transmitted, for an account that is not a member (a pending
#   invitation is not a membership), for a member of another party and for an
#   unknown party;
# - streams, named from the id of the party (never from the raw parameter):
#   the game master streams from "party:<id>:gm" (other streams of the same
#   party allowed), a player streams from "party:<id>:table" only;
# - on subscription the channel transmits (to the subscriber only, never a
#   broadcast) one message `{ "event" => "initial_state", "map" => map }`:
#   `map` is `GmProjection.map_state(map_state)` for the game master and
#   `TableProjection.map_state(map_state)` for a player, nil when the party
#   has no map yet or when its map is not published to the players yet
#   (Trello ULioS5NQ; the game master always gets his projection);
# - `GmProjection.map_state(map)` returns a Hash with at least `width`,
#   `height`, `cells` (cells[y][x], the cell kinds) and `start_points`;
#   `TableProjection.map_state(map)` returns a Hash whose keys are taken from
#   TABLE_MAP_KEYS only, with at least `width`, `height` and `cells`; the
#   fog of war filters it (spec/support/fog_of_war_helpers.rb). Both list
#   their fields explicitly: neither
#   calls as_json / to_json / serializable_hash / attributes on the model.
#   Keys may be strings or symbols.
module PartyChannelHelpers
  # Allow-list of the player view of the map. Whether players see the start
  # point is not decided by the ticket: allowed, not required.
  TABLE_MAP_KEYS = %w[width height cells fog start_points].freeze
  REQUIRED_TABLE_MAP_KEYS = %w[width height cells].freeze
  GM_MAP_KEYS = %w[width height cells start_points].freeze
  # Model internals that no view of the map carries.
  INTERNAL_KEYS = %w[id party_id created_at updated_at].freeze
  # Serialization shortcuts that would bypass an explicit allow-list.
  BULK_SERIALIZERS = %i[as_json to_json serializable_hash attributes].freeze

  def gm_stream(party) = "party:#{party.id}:gm"
  def table_stream(party) = "party:#{party.id}:table"

  # Every stream name of +party+ (any audience).
  def party_stream?(stream, party) = stream.start_with?("party:#{party.id}:")

  # A party with its game master and one player (both accepted members).
  def table_of_three
    party = create(:party)
    gm = create(:user)
    player = create(:user)
    create(:party_membership, :game_master, party: party, user: gm)
    create(:party_membership, :player, party: party, user: player)
    [ party, gm, player ]
  end

  # A 5 x 3 map with a wall, a city, a building, terrain and a start point,
  # so that every cell kind and the start point are observable. Published by
  # default: a player only sees a published map (Trello ULioS5NQ).
  def detailed_map_for(party, published: true)
    kinds = MapState::CELL_KINDS.map(&:to_s)
    pick = ->(pattern) { kinds.find { |key| key.match?(pattern) } }
    cells = Array.new(3) { Array.new(5) { pick.call(/empty|vide/) } }
    cells[0][1] = pick.call(/wall|mur/)
    cells[1][3] = pick.call(/city|ville/)
    cells[2][4] = pick.call(/building|batiment|bâtiment/)
    cells[2][0] = pick.call(/terrain/)
    traits = published ? [ :published ] : []
    create(:map_state, *traits, party: party, width: 5, height: 3, cells: cells, start_points: [ [ 2, 1 ] ])
  end

  # Messages broadcast so far on any stream (test cable adapter).
  def broadcasts_count = (ActionCable.server.pubsub.instance_variable_get(:@channels_data) || {}).values.sum(&:size)

  def subscribe_as(user, party_id)
    stub_connection current_user: user, tv_link: nil
    subscribe(party_id: party_id)
  end

  # The transmitted messages, keys as strings.
  def received_messages = transmissions.map { |message| deep_stringify(message) }

  def initial_states = received_messages.select { |message| message["event"] == "initial_state" }

  def deep_stringify(value)
    value.respond_to?(:deep_stringify_keys) ? value.deep_stringify_keys : value
  end

  # The map Hash of a projection with string keys, cell kinds and coordinates
  # normalized so that symbols and strings compare equal.
  def normalized_map(map)
    map = deep_stringify(map)
    map.merge(
      "cells" => map["cells"]&.map { |row| row.map(&:to_s) },
      "start_points" => map["start_points"]&.map { |point| point.map(&:to_i) }
    ).compact
  end
end

RSpec.configure { |config| config.include PartyChannelHelpers, party_channel: true }
