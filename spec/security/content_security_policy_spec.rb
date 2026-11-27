require "rails_helper"

# Acceptance (ticket "Activer une Content Security Policy stricte à nonce"):
# every HTML response carries a strict nonce-based CSP, the nonce of the header
# matches the nonce of the inline tags, and the Vite dev server origin is
# allowed in development only.
RSpec.describe "Content Security Policy", type: :request do
  include CableHelpers

  def csp_header
    response.headers["Content-Security-Policy"]
  end

  def directive(name)
    csp_header.to_s.split(";").map(&:strip).find { |part| part.split.first == name }.to_s
  end

  def header_nonce(name)
    directive(name)[/'nonce-([^']+)'/, 1]
  end

  context "when a plain HTML page is requested (sign-in page)" do
    before { get new_user_session_path }

    it "sends a Content-Security-Policy header that is enforced (not report-only)" do
      expect(csp_header).to be_present
      expect(response.headers["Content-Security-Policy-Report-Only"]).to be_blank
    end

    it "never allows 'unsafe-inline' or 'unsafe-eval' in script-src and style-src" do
      %w[script-src style-src].each do |name|
        expect(directive(name)).to be_present, "#{name} is missing"
        expect(directive(name)).not_to include("unsafe-inline")
        expect(directive(name)).not_to include("unsafe-eval")
      end
    end

    it "does not allow any Vite dev server origin in the test environment" do
      expect(csp_header).not_to match(%r{localhost|127\.0\.0\.1|\[::1\]|\bwss?:})
    end

    it "contains default-src 'self'" do
      expect(directive("default-src").split).to eq(%w[default-src 'self'])
    end

    it "contains object-src 'none'" do
      expect(directive("object-src").split).to eq(%w[object-src 'none'])
    end

    it "contains frame-ancestors 'none'" do
      expect(directive("frame-ancestors").split).to eq(%w[frame-ancestors 'none'])
    end

    it "contains base-uri 'self'" do
      expect(directive("base-uri").split).to eq(%w[base-uri 'self'])
    end

    it "carries a nonce in script-src" do
      expect(header_nonce("script-src")).to be_present
    end

    it "carries a nonce in style-src" do
      expect(header_nonce("style-src")).to be_present
    end

    it "exposes the same nonce in the csp-nonce meta tag" do
      meta_nonce = response.body[/<meta name="csp-nonce" content="([^"]+)"/, 1]
      expect(meta_nonce).to be_present
      expect(meta_nonce).to eq(header_nonce("script-src"))
    end
  end

  context "when the React island demonstration page is requested" do
    let(:demo_path) { application_route_paths.grep(/demo/).first.to_s }

    before do
      get demo_path
    end

    it "uses the header nonce on every inline or bundled script tag" do
      nonce = header_nonce("script-src")
      expect(nonce).to be_present
      script_tags = response.body.scan(/<script\b[^>]*>/)
      expect(script_tags).not_to be_empty
      script_tags.each { |tag| expect(tag).to include(%(nonce="#{nonce}")) }
    end

    it "uses the header nonce on every inline style tag and stylesheet link" do
      nonce = header_nonce("style-src")
      expect(nonce).to be_present
      style_tags = response.body.scan(/<style\b[^>]*>/) + response.body.scan(/<link\b[^>]*rel="stylesheet"[^>]*>/)
      style_tags.each { |tag| expect(tag).to include(%(nonce="#{nonce}")) }
    end

    it "uses the same nonce for script-src and style-src" do
      expect(header_nonce("style-src")).to eq(header_nonce("script-src"))
    end

    it "gives a different nonce on a fresh request without session, or ties it to the session" do
      first = header_nonce("script-src")
      reset!
      get demo_path
      second = header_nonce("script-src")
      expect(second).to be_present
      expect(second).not_to eq(first)
    end
  end
end
