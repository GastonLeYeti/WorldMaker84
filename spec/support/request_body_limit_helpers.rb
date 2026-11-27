# Helpers for the acceptance specs of Trello bsgteaoX "Limiter la taille du
# corps des requêtes HTTP (413 au-delà)".
#
# Contract fixed by the acceptance specs (the ticket leaves the mechanism and the value free,
# the specs need fixed names):
# - the limit is enforced by a Rack middleware of the Rails application named
#   `RequestBodyLimit`, so that RSpec exercises it (Thruster runs only in
#   front of Puma in the container and is absent from the test stack). A
#   Thruster `MAX_REQUEST_BODY` may be added on top, it is not tested here;
# - `RequestBodyLimit::MAX_BYTES` (Integer, in bytes) is the limit. Its value
#   is not decided by the client; the security review suggested 1 to 2 MB. The developer
#   picks it and justifies it in the PR, the specs only read the constant;
# - a body of at most MAX_BYTES bytes goes through unchanged; a body of
#   MAX_BYTES + 1 bytes or more is answered 413 before any body parsing,
#   session, Devise or routing: the middleware sits before
#   Rack::MethodOverride (which parses form bodies), on every route;
# - an announced Content-Length above the limit is refused without reading
#   the body; a body without Content-Length (chunked) is read at most a little
#   past the limit, never in full;
# - docs/securite.md states the value (in bytes, or in Mo / Mio / MB / MiB).
module RequestBodyLimitHelpers
  FORM_TYPE = "application/x-www-form-urlencoded".freeze

  def max_bytes = RequestBodyLimit::MAX_BYTES

  # A form-urlencoded body of exactly +size+ bytes: +fields+ followed by a
  # trailing `padding` field the application ignores.
  def form_body_of(size, fields)
    base = URI.encode_www_form(fields.to_a + [ [ "padding", "" ] ])
    missing = size - base.bytesize
    raise ArgumentError, "fields alone exceed #{size} bytes" if missing.negative?

    base + ("a" * missing)
  end

  # A JSON body of exactly +size+ bytes: +payload+ plus a `padding` key the
  # application ignores (whitelisted parameters only).
  def json_body_of(size, payload)
    base = JSON.generate(payload.merge(padding: ""))
    missing = size - base.bytesize
    raise ArgumentError, "payload alone exceeds #{size} bytes" if missing.negative?

    base.sub(/"padding":""/) { %("padding":"#{'a' * missing}") }
  end

  # Posts a raw form body as the current session.
  def post_raw_form(path, body, method: :post)
    process(method, path, params: body, headers: { "CONTENT_TYPE" => FORM_TYPE })
  end

  def sign_in_fields(account, token)
    { "authenticity_token" => token, "user[email]" => account.email, "user[password]" => valid_password }
  end

  # "controller#action" of every action started while the block runs.
  def controller_actions_during
    started = []
    subscriber = ActiveSupport::Notifications.subscribe("start_processing.action_controller") do |*, payload|
      started << "#{payload[:controller]}##{payload[:action]}"
    end
    yield
    started
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  # True when the current session is signed in (the account page answers).
  def signed_in?
    get "/users/edit"
    response.successful?
  end

  # A rack.input that produces +total+ bytes on demand and counts what is read,
  # so a spec can tell a bounded read from a full one.
  class CountingInput
    attr_reader :bytes_read

    def initialize(total)
      @remaining = total
      @bytes_read = 0
    end

    def read(length = nil, buffer = nil)
      return (length.nil? ? +"" : nil) if @remaining.zero?

      size = length.nil? ? @remaining : [ length, @remaining ].min
      consume(size, buffer)
    end

    def gets = read(16_384)

    def each
      while (chunk = read(16_384))
        yield chunk
      end
    end

    def rewind = 0

    def close = nil

    private

    def consume(size, buffer)
      @remaining -= size
      @bytes_read += size
      chunk = "a" * size
      buffer ? buffer.replace(chunk) : chunk
    end
  end

  # Calls the whole Rails application with a POST form request whose body is
  # +input+; +content_length+ nil sends it chunked (no Content-Length).
  def call_application_with(input, content_length:, path: "/users/sign_in")
    env = Rack::MockRequest.env_for(path, method: "POST", "CONTENT_TYPE" => FORM_TYPE)
    env.delete("CONTENT_LENGTH")
    env["rack.input"] = input
    content_length ? env["CONTENT_LENGTH"] = content_length.to_s : env["HTTP_TRANSFER_ENCODING"] = "chunked"
    status, _headers, body = Rails.application.call(env)
    body.close if body.respond_to?(:close)
    status
  end
end

RSpec.configure { |config| config.include RequestBodyLimitHelpers, request_body_limit: true }
