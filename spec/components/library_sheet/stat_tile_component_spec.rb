require "rails_helper"

RSpec.describe StatTileComponent, type: :component do
  it "shows the label, the value and the hint" do
    node = render_inline(described_class.new(label: "Initiative", value: "+2", hint: "d20 + Dextérité"))

    expect(node.at_css(".ds-stat-tile__label").text).to eq("Initiative")
    expect(node.at_css(".ds-stat-tile__value").text).to eq("+2")
    expect(node.at_css(".ds-stat-tile__hint").text).to eq("d20 + Dextérité")
  end

  it "adds the secret badge to a secret tile" do
    node = render_inline(described_class.new(label: "PV", value: 34, secret: true))

    expect(node.at_css(".ds-stat-tile--secret .ds-secret-badge")).not_to be_nil
  end

  it "has no secret badge otherwise" do
    expect(render_inline(described_class.new(label: "Défense", value: 13)).at_css(".ds-secret-badge")).to be_nil
  end
end
