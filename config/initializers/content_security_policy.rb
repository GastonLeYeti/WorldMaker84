# Be sure to restart your server when you modify this file.

# Strict, nonce-based Content Security Policy sent on every HTML response
# (see docs/securite.md). Neither 'unsafe-inline' nor 'unsafe-eval' is ever
# allowed: inline <script>/<style> tags and stylesheet/script includes must
# carry the per-request nonce.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src     :self
    policy.object_src      :none
    policy.frame_ancestors :none
    policy.base_uri        :self
    policy.script_src      :self
    policy.style_src       :self
    policy.connect_src     :self
    policy.img_src         :self, :data
    policy.font_src        :self
    policy.form_action     :self

    # The Vite dev server (HTTP assets and hot reload WebSocket) is allowed in
    # development only, never in test or production.
    if Rails.env.development?
      vite_port = ViteRuby.config.port
      vite_hosts = [ "localhost", "127.0.0.1" ]
      vite_http = vite_hosts.map { |host| "http://#{host}:#{vite_port}" }
      vite_ws = vite_hosts.map { |host| "ws://#{host}:#{vite_port}" }

      policy.script_src(*policy.script_src, *vite_http)
      policy.style_src(*policy.style_src, *vite_http)
      policy.connect_src(*policy.connect_src, *vite_http, *vite_ws)
    end
  end

  # A fresh random nonce per request, applied to script-src and style-src.
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src style-src]

  # Adds the nonce to javascript_tag, javascript_include_tag and stylesheet_link_tag.
  config.content_security_policy_nonce_auto = true
end
