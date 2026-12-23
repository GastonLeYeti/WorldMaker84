# Fog of war of a party, computed by the server only. What is "currently
# visible" is the union of the fields of view (Fog::SymmetricShadowcasting,
# radius of Rules::VisionRadius, only walls block the sight) of the pawns whose
# character belongs to a player online on the party channel. The game master
# and the TV screens contribute nothing. The cells ever seen are kept in
# map_states.seen_cells, a history shared by the party that only grows. When
# the game master switches the memory off (map_states.fog_memory), the fog is
# binary: the history is neither read nor enriched, only kept as it is.
#
# Players and TV receive a map where a never seen cell has no kind
# (TableProjection) and only the pawns standing on a visible cell.
class PartyVision
  class << self
    # Set of the [x, y] cells currently visible on +map+; empty while the map
    # is missing or unpublished (the table and the screen see nothing yet).
    def visible_cells(map)
      return Set.new unless map&.published?

      field_of_view(map, online_pawns(map))
    end

    # Cells in the field of view of +pawn+ alone (what its player sees as soon
    # as he is online), online or not.
    def pawn_view(map, pawn)
      field_of_view(map, [ pawn ])
    end

    # State of a cell for the table: "visible", "seen" or "unseen".
    def fog_matrix(map, visible)
      history = map.fog_memory? ? map.seen_cells : ""
      Array.new(map.height) do |y|
        Array.new(map.width) do |x|
          if visible.include?([ x, y ]) then "visible"
          elsif Fog::SeenBitmap.seen?(history, width: map.width, x: x, y: y) then "seen"
          else "unseen"
          end
        end
      end
    end

    # Recomputes the vision of a published map, adds the newly visible cells to
    # the history and sends fog_updated to the table and to the screen.
    # Returns the visible cells (nil when there is nothing to do).
    def recompute_and_broadcast(map)
      return unless map&.published?

      visible = refresh_history(map)
      broadcast_fog(map, visible)
      visible
    end

    # Sends fog_updated (the filtered map, the visible pawns and creature
    # instances) to the table and to the screen, for a history already
    # refreshed with +visible+. During a combat the order is sent again: the
    # creatures it lists depend on what the players see.
    def broadcast_fog(map, visible)
      message = { event: "fog_updated", map: TableProjection.map_state(map, visible: visible),
                  tokens: TvProjection.tokens(map, visible: visible),
                  creature_tokens: TableProjection.creature_tokens(map, visible: visible) }
      ActionCable.server.broadcast(PartyChannel.stream_name(map.party_id, :table), message)
      TvScreenBroadcast.call(map.party_id) { message }
      CombatBroadcast.combat(map.party) if Combat.active.exists?(party_id: map.party_id)
    end

    # Same as above for the map of a party, when it has one.
    def recompute_party(party_id)
      recompute_and_broadcast(MapState.find_by(party_id: party_id))
    end

    # Adds the cells currently visible to the history, under a row lock so
    # that two simultaneous moves never erase a cell seen by the other.
    # Reloads +map+ with the stored history and returns the visible cells.
    def refresh_history(map)
      visible = nil
      map.with_lock do
        # Computed on the map as reloaded by the lock: a resize meanwhile
        # can never shift the bits of the history.
        visible = visible_cells(map)
        merge_into_history(map, visible) if map.fog_memory?
      end
      visible
    end

    # What the table and the screen can see of +map+: visible cells, seen
    # cells and visible pawns. Two equal signatures need no new broadcast.
    def signature(map, visible = visible_cells(map))
      [ visible, (map.seen_cells if map.fog_memory?), map.fog_memory?, TableProjection.visible_pawns(map, visible).map { |pawn| [ pawn.id, pawn.x, pawn.y ] },
        TableProjection.creature_tokens(map, visible: visible) ]
    end

    private

    # Adds +visible+ to the stored history of +map+ (row already locked).
    def merge_into_history(map, visible)
      merged = Fog::SeenBitmap.merge(map.seen_cells, width: map.width, height: map.height, cells: visible)
      map.update_columns(seen_cells: merged) unless merged == map.seen_cells
    end

    # Union of the fields of view of +pawns+ on the cells of +map+.
    def field_of_view(map, pawns)
      sources = pawns.map do |pawn|
        { origin: [ pawn.x, pawn.y ], radius: Rules::VisionRadius.call(character: pawn.character).radius }
      end
      return Set.new if sources.empty?

      Fog::SymmetricShadowcasting.visible_union(grid: Fog::CellsGrid.new(map.cells), sources: sources)
    end

    # Pawns of the players online on the party channel.
    def online_pawns(map)
      online = ChannelPresence.live.party_tabs.where(party_id: map.party_id).select(:user_id)
      players = PartyMembership.player.where(party_id: map.party_id, user_id: online).select(:user_id)
      map.token_positions.joins(:character).where(characters: { user_id: players })
         .includes(character: %i[race job bonus_skill])
    end
  end
end
