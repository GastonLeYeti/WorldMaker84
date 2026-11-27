require "rails_helper"

# Acceptance (return from human testing, ticket "Installer Devise"):
# - a blank MAILER_SENDER falls back on the neutral default sender;
# - the Devise initializer carries no secret-looking hexadecimal string,
#   even inside comments (secret scanners do not skip comments).
RSpec.describe "Devise initializer hardening" do
  include AccountsHelpers

  INITIALIZER = "config/initializers/devise.rb".freeze
  DEFAULT_SENDER_PATTERN = /\A[^<>\n]*<?no-reply@example\.com>?\z/

  # Records every setter called on the Devise config, nested ones included.
  class RecordingConfig
    attr_reader :values

    def initialize(values = {})
      @values = values
    end

    def method_missing(name, *args)
      if name.to_s.end_with?("=")
        @values[name.to_s.chomp("=").to_sym] = args.first
      else
        RecordingConfig.new(@values)
      end
    end

    def respond_to_missing?(*) = true
  end

  # Evaluates the initializer with MAILER_SENDER set to +value+ (nil = unset)
  # and returns the mailer_sender it assigns.
  def evaluated_mailer_sender(value)
    original = ENV.fetch("MAILER_SENDER", nil)
    value.nil? ? ENV.delete("MAILER_SENDER") : ENV["MAILER_SENDER"] = value
    config = RecordingConfig.new
    allow(Devise).to receive(:setup).and_yield(config)
    load Rails.root.join(INITIALIZER).to_s
    config.values.fetch(:mailer_sender)
  ensure
    original.nil? ? ENV.delete("MAILER_SENDER") : ENV["MAILER_SENDER"] = original
  end

  describe "mailer_sender" do
    it "falls back on the neutral default when MAILER_SENDER is unset" do
      expect(evaluated_mailer_sender(nil)).to match(DEFAULT_SENDER_PATTERN)
    end

    it "falls back on the neutral default when MAILER_SENDER is empty (as in .env.example)" do
      expect(evaluated_mailer_sender("")).to match(DEFAULT_SENDER_PATTERN)
    end

    it "falls back on the neutral default when MAILER_SENDER is blank" do
      expect(evaluated_mailer_sender("  \t ")).to match(DEFAULT_SENDER_PATTERN)
    end

    it "uses MAILER_SENDER when it is set" do
      expect(evaluated_mailer_sender("Atelier <no-reply@mail.example.org>"))
        .to eq("Atelier <no-reply@mail.example.org>")
    end

    it "keeps the .env.example comment true: empty means a neutral placeholder" do
      env_example = read_repository_file(".env.example")

      expect(env_example).to match(/^MAILER_SENDER=\s*$/)
      expect(evaluated_mailer_sender("")).to include("example.com")
    end
  end

  describe "secret-looking strings" do
    it "contains no hexadecimal string of 64 characters or more, even in comments" do
      long_hex = read_repository_file(INITIALIZER).scan(/\b[0-9a-fA-F]{64,}\b/)

      expect(long_hex).to be_empty
    end
  end
end
