module Pawns
  # Pure rule: the cell where a new pawn is put. The start point when it is free,
  # otherwise the nearest free, non-wall cell of the grid. Distance is the
  # squared Euclidean distance to the start point (so diagonal neighbours rank
  # after orthogonal ones); ties go to the upper row, then the left column.
  module NearestFreeCell
    # cells: cells[y][x] kinds; start: [x, y]; taken: array of [x, y]. Returns [x, y] or nil.
    def self.call(cells:, start:, taken:)
      occupied = taken.to_set
      candidates(cells, start).find { |cell| !occupied.include?(cell) }
    end

    # Every non-wall cell sorted by distance to the start, then y, then x.
    def self.candidates(cells, start)
      all = cells.each_with_index.flat_map do |row, y|
        row.each_with_index.filter_map { |kind, x| [ x, y ] unless kind == "wall" }
      end
      all.sort_by { |x, y| [ (x - start[0])**2 + (y - start[1])**2, y, x ] }
    end
    private_class_method :candidates
  end
end
