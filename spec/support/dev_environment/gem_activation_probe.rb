# Loaded with RUBYOPT=-r into a bin/ script under test. When the script sets up
# the bundle (`require "bundler/setup"`), writes to GEM_ACTIVATION_PROBE_OUTPUT the
# gems (uri, digest...) it activated before, one per line, then stops the
# script. A gem activated before Bundler gets whichever version RubyGems picks
# (the one shipped with Ruby for a default gem), and Bundler.setup fails as
# soon as Gemfile.lock pins another one.
module GemActivationProbe
  # Gems Ruby itself activates at startup, before the script runs.
  STARTUP = Gem.loaded_specs.keys.freeze

  module_function

  # Gems activated since startup, Bundler excluded.
  def activated_early
    Gem.loaded_specs.keys - STARTUP - [ "bundler" ]
  end

  # Writes the report and ends the script without running anything else.
  def report_and_stop
    File.write(ENV.fetch("GEM_ACTIVATION_PROBE_OUTPUT"), activated_early.join("\n"))
    exit!(0)
  end
end

module Kernel
  alias_method :gem_activation_probe_original_require, :require
  private :gem_activation_probe_original_require

  # Reports the gems activated before the bundle is set up.
  def require(path)
    GemActivationProbe.report_and_stop if path == "bundler/setup"
    gem_activation_probe_original_require(path)
  end
  private :require
end
