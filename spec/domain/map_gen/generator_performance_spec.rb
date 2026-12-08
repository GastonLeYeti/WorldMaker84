# frozen_string_literal: true

require "rails_helper"

# Guards against quadratic wall placement: the generator feeds an HTTP preview,
# so a 100x100 map must stay fast for every ambiance.
RSpec.describe MapGen::Generator, "performance" do
  def elapsed
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    yield
    Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  end

  MapGen::Generator::AMBIANCES.each do |ambiance|
    it "generates a full-density 100x100 #{ambiance} map in under 0.5 s" do
      duration = elapsed do
        described_class.call(width: 100, height: 100, ambiance: ambiance, cities: 2, density: 100, seed: 1)
      end

      expect(duration).to be < 0.5
    end
  end

  it "keeps the same map for the same seed at full size" do
    settings = { width: 100, height: 100, ambiance: "underground", cities: 2, density: 100, seed: 7 }

    expect(described_class.call(**settings).cells).to eq(described_class.call(**settings).cells)
  end

  it "carves the corridors of a full-density 100x100 map in under 0.5 s" do
    result = nil
    duration = elapsed do
      result = described_class.call(width: 100, height: 100, ambiance: "city", cities: 2, density: 100, seed: 3)
    end

    x, y = result.start_points.first
    expect(result.cells[y][x]).not_to eq("wall")
    expect(duration).to be < 0.5
  end
end
