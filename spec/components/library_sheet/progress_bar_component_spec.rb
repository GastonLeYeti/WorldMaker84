require "rails_helper"

RSpec.describe ProgressBarComponent, type: :component do
  it "is a named progressbar carrying the server figures" do
    node = render_inline(described_class.new(value: 12, max: 20)).at_css("[role=progressbar]")

    expect(node["aria-valuenow"]).to eq("12")
    expect(node["aria-valuemax"]).to eq("20")
    expect(node["aria-label"]).to eq("Points de vie : 12 sur 20")
    expect(node.at_css(".ds-progress__fill")["style"]).to include("60.0%")
  end

  it "clamps the value into the range" do
    expect(render_inline(described_class.new(value: 50, max: 20)).at_css("[role=progressbar]")["aria-valuenow"]).to eq("20")
  end

  %i[wounded critical down].each do |state|
    it "marks the #{state} state" do
      expect(render_inline(described_class.new(value: 3, max: 20, state: state)).at_css(".ds-progress")["class"]).to include("ds-progress--#{state}")
    end
  end

  it "rejects an unknown state and an empty maximum" do
    expect { described_class.new(value: 1, max: 2, state: :dead) }.to raise_error(ArgumentError)
    expect { described_class.new(value: 0, max: 0) }.to raise_error(ArgumentError)
  end
end
