module Fog
  # History of the seen cells of a grid, as a bitmap: bit (y * width + x) of
  # the string (least significant bit first in each byte) is set when the cell
  # [x, y] has been seen. The history only ever grows: the only way to add to
  # it is `merge`. Pure Ruby, no database.
  module SeenBitmap
    module_function

    # Bitmap holding the cells already in +bitmap+ plus +cells+ (an Enumerable
    # of [x, y] pairs inside the grid).
    def merge(bitmap, width:, height:, cells:)
      bytes = padded_bytes(bitmap, width * height)
      cells.each do |(x, y)|
        index = (y * width) + x
        bytes[index / 8] |= 1 << (index % 8)
      end
      bytes.pack("C*")
    end

    # True when the bit of cell [x, y] is set.
    def seen?(bitmap, width:, x:, y:)
      index = (y * width) + x
      byte = bitmap.getbyte(index / 8)
      !byte.nil? && byte.anybits?(1 << (index % 8))
    end

    # Bytes of +bitmap+ extended with zeros to hold +size+ bits.
    def padded_bytes(bitmap, size)
      bytes = bitmap.to_s.bytes
      bytes.fill(0, bytes.size...((size + 7) / 8))
    end
    private_class_method :padded_bytes
  end
end
