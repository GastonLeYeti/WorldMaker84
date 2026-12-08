# Factory of the TokenPosition model (Trello MSMF2kjj "Pions : modèle
# TokenPosition et placement initial").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones, following docs/architecture.md):
# - table `token_positions`; `belongs_to :map_state` and `belongs_to
#   :character`, both NOT NULL with a foreign key; integer columns `x` and `y`,
#   NOT NULL (x = column, y = row, row 0 on top, as MapState#cells[y][x]);
# - unique index on `character_id` (one pawn per character), so that a direct
#   insertion of a second pawn raises ActiveRecord::RecordNotUnique;
# - validations: the cell lies inside the grid of the map (0 <= x < width,
#   0 <= y < height), is not a wall, the character has no other pawn, and the
#   character belongs to the party of the map;
# - initial placement: when a Character is saved for the first time in a party
#   whose map has a start point, its pawn is put on the start point or, when it
#   is taken, on the nearest free cell (never a wall, never a taken cell);
# - `TokenPositionPolicy` (role read from PartyMembership only): show? for the
#   game master and, once the map is published, the players of the party of
#   the map (Trello lIJwq10p); create?, update? and
#   destroy? for its game master only; nothing for a visitor. Its `Scope`
#   holds the pawns of the parties the user is a member of; nothing for a
#   visitor.
#
# Creating a sheet may already have placed its pawn automatically: `create`
# replaces that pawn by the one described here, so the factory always yields
# exactly the requested position.
FactoryBot.define do
  factory :token_position do
    map_state
    character { association :character, party: map_state.party }
    x { 0 }
    y { 0 }

    to_create do |token|
      TokenPosition.where(character_id: token.character_id).delete_all
      token.save!
    end
  end
end
