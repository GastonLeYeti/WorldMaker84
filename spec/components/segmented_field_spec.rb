require "rails_helper"

# Developer tests of SegmentedComponent used inside a form (field:).
RSpec.describe SegmentedComponent, type: :component do
  let(:options) { [ [ "a", "A" ], [ "b", "B" ] ] }

  it "renders submit buttons carrying the field and their value" do
    html = render_inline(described_class.new(label: "Vue", options: options, selected: "a", field: "user[x]"))

    buttons = html.css("button")
    expect(buttons.map { |b| [ b["type"], b["name"], b["value"] ] }).to eq([ %w[submit user[x] a], %w[submit user[x] b] ])
  end

  it "keeps plain buttons without a field" do
    html = render_inline(described_class.new(label: "Vue", options: options, selected: "a"))

    expect(html.css("button").map { |b| [ b["type"], b["name"] ] }).to eq([ [ "button", nil ], [ "button", nil ] ])
  end
end
