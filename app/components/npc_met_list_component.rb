# NPCs met by the players: a list shared by the whole table (only the NPCs the
# game master revealed are in it) with each player's own private note. The
# server sends the revealed NPCs and the viewer's note only, never another
# player's note nor an unrevealed NPC.
class NpcMetListComponent < ViewComponent::Base
  Npc = Data.define(:name, :description, :note) do
    def initialize(note: nil, **rest) = super
  end

  def initialize(npcs:)
    @npcs = npcs
    super()
  end

  attr_reader :npcs
end
