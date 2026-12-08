require "stringio"

# Rack middleware refusing, with a 413, any request whose body is larger than
# MAX_BYTES, before routing, parsing or any controller runs.
#
# - An announced Content-Length above the limit is refused without reading the
#   body.
# - A body with no announced length (chunked) is read in small pieces and
#   refused as soon as it passes the limit; a body within the limit is kept in
#   memory and handed to the application.
#
# Mounted before Rack::MethodOverride (see config/application.rb), which is the
# first component to parse a form body.
class RequestBodyLimit
  # 1 MiB: a full 100 x 100 map edit (10 000 changes) weighs about 0.5 MiB, and
  # no file upload exists. Keep it identical to MAX_REQUEST_BODY (Dockerfile) and
  # to docs/securite.md. It must stay below 4 MiB, the limit of Rack's form parser.
  MAX_BYTES = 1_048_576
  READ_SIZE = 16_384

  def initialize(app)
    @app = app
  end

  # Rack entry point.
  def call(env)
    return too_large if announced_too_large?(env)
    return @app.call(env) unless chunked?(env)

    buffer = read_within_limit(env["rack.input"])
    return too_large unless buffer

    env["rack.input"] = buffer
    env["CONTENT_LENGTH"] = buffer.size.to_s
    env.delete("HTTP_TRANSFER_ENCODING")
    @app.call(env)
  end

  private

  def announced_too_large?(env)
    length = env["CONTENT_LENGTH"]
    !length.nil? && length.to_s.match?(/\A\d+\z/) && length.to_i > MAX_BYTES
  end

  def chunked?(env)
    env["CONTENT_LENGTH"].nil? && env["HTTP_TRANSFER_ENCODING"].to_s.downcase.include?("chunked")
  end

  # Returns a rewound StringIO with the whole body, or nil above MAX_BYTES.
  def read_within_limit(input)
    buffer = StringIO.new("".b)
    while (piece = input.read(READ_SIZE))
      buffer.write(piece)
      return nil if buffer.size > MAX_BYTES
    end
    buffer.rewind
    buffer
  end

  def too_large
    body = "Payload Too Large"
    [ 413, { "content-type" => "text/plain", "content-length" => body.bytesize.to_s }, [ body ] ]
  end
end
