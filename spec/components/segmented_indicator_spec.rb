require "rails_helper"

# Developer tests of the sliding pill of SegmentedComponent: one decorative
# indicator, aria-pressed stays the only announced state.
RSpec.describe SegmentedComponent, type: :component do
  def render_segmented(count: 2, selected: "a", disabled: false)
    options = %w[a b c d].first(count).map { |value| [ value, value.upcase ] }
    render_inline(described_class.new(label: "Vue", options: options, selected: selected, disabled: disabled))
  end

  [ 2, 3, 4 ].each do |count|
    it "renders exactly one decorative indicator with #{count} segments" do
      indicators = render_segmented(count: count).css(".ds-segmented__indicator")

      expect(indicators.length).to eq(1)
      expect(indicators.first["aria-hidden"]).to eq("true")
      expect(indicators.first["data-segmented-target"]).to eq("indicator")
    end
  end

  it "keeps aria-pressed consistent with the selection, the indicator never being a button" do
    html = render_segmented(count: 3, selected: "b")

    expect(html.css("button").map { |b| b["aria-pressed"] }).to eq(%w[false true false])
    expect(html.css(".ds-segmented__indicator[aria-pressed], .ds-segmented__indicator button")).to be_empty
  end

  it "wires the segmented Stimulus controller on the group, with no inline style" do
    group = render_segmented.at_css("[role=group]")

    expect(group["data-controller"]).to eq("segmented")
    expect(group.to_html).not_to include("style=")
  end

  it "marks a disabled control on the group and on every segment" do
    html = render_segmented(disabled: true)

    expect(html.at_css("[role=group]")["class"]).to include("ds-segmented--disabled")
    expect(html.css("button").map { |b| b["disabled"] }).to all(be_present)
  end
end
