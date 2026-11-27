require "rails_helper"
require "tmpdir"

# Acceptance (ticket "Protection CSRF garantie sur toute mutation"): an
# automated guard fails when a controller disables or weakens CSRF
# verification, naming the faulty file; it passes on the code of main.
RSpec.describe "CSRF guard over app/" do
  # Patterns that disable or weaken the verification in Ruby sources.
  WEAKENING_PATTERNS = [
    /\bskip_forgery_protection\b/,
    /skip_(before|around|after)_action\s*\(?\s*:verify_authenticity_token/,
    /protect_from_forgery[^\n]*(null_session|reset_session)/,
    /protect_from_forgery\s+(?:only|except):/,
    /allow_forgery_protection\s*=\s*false/,
    /def\s+verify_authenticity_token\b/,
    /def\s+verified_request\?/,
    /def\s+handle_unverified_request\b/,
    /forgery_protection_strategy\s*=/
  ].freeze

  def faulty_files(root)
    Dir.glob(File.join(root, "**/*.rb")).select do |file|
      code = File.readlines(file).reject { |line| line.strip.start_with?("#") }.join
      WEAKENING_PATTERNS.any? { |pattern| code.match?(pattern) }
    end
  end

  def faulty_names(source)
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "faulty_controller.rb"), source)
      faulty_files(dir).map { |file| File.basename(file) }
    end
  end

  it "passes on the code of app/ (main)" do
    expect(faulty_files(Rails.root.join("app").to_s)).to be_empty
  end

  it "flags a controller that skips the verification" do
    expect(faulty_names("class X < ApplicationController\n  skip_before_action :verify_authenticity_token\nend\n")).to eq([ "faulty_controller.rb" ])
  end

  it "flags a controller that uses skip_forgery_protection" do
    expect(faulty_names("class X < ApplicationController\n  skip_forgery_protection\nend\n")).to eq([ "faulty_controller.rb" ])
  end

  it "flags a null session instead of a rejection" do
    expect(faulty_names("class X < ApplicationController\n  protect_from_forgery with: :null_session\nend\n")).to eq([ "faulty_controller.rb" ])
  end

  it "does not flag a commented-out line" do
    expect(faulty_names("class X < ApplicationController\n  # skip_forgery_protection is forbidden\nend\n")).to be_empty
  end
end
