# A fake random source for domain specs: it hands out predetermined die faces
# in order and records every draw, so a spec can force "two d20 at 4 and 17"
# or check that no die was rolled at all.
#
# It answers the Rng port the same way Ruby's Random / SecureRandom do:
#   rand(1..20) -> the scripted face (inclusive range)
#   rand(20)    -> the scripted face minus one (zero-based integer bound)
# so the engine may use either convention.
class ScriptedRng
  attr_reader :draws

  def initialize(*faces)
    @faces = faces.flatten
    @draws = 0
  end

  # Returns the next scripted face, converted to the convention of the argument.
  def rand(bound)
    face = next_face
    case bound
    when Range then checked_face(face, bound)
    when Integer then checked_face(face, 1..bound) - 1
    else raise ArgumentError, "ScriptedRng only supports rand(Range) or rand(Integer), got #{bound.inspect}"
    end
  end

  private

  # Pops the next face; running out means the engine rolled more dice than expected.
  def next_face
    raise "ScriptedRng exhausted after #{@draws} draws" if @faces.empty?

    @draws += 1
    @faces.shift
  end

  # Guards against a scripted face that the requested die cannot show.
  def checked_face(face, range)
    raise "scripted face #{face} outside #{range}" unless range.cover?(face)

    face
  end
end
