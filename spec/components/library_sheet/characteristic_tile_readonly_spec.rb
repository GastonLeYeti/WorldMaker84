require "rails_helper"

RSpec.describe CharacteristicTileComponent, "read-only", type: :component do
  let(:values) { { total: 7, modifier: -2, base: 10, race: -2, job: 0, points: -1 } }

  it "shows the breakdown Base · Race · Métier · Points without any control" do
    node = render_inline(described_class.new(key: :dexterity, values: values))

    expect(node.css("dt").map(&:text)).to eq(%w[Base Race Métier Points])
    expect(node.css("dd").map(&:text)).to eq([ "10", "−2", "0", "−1" ])
    expect(node.at_css(".characteristic-tile__total").text).to eq("7")
    expect(node.css("button, input, form")).to be_empty
  end

  it "marks a malus tile" do
    expect(render_inline(described_class.new(key: :dexterity, values: values)).at_css(".characteristic-tile--malus")).not_to be_nil
  end

  it "adds the secret badge for the game master's view only when asked" do
    expect(render_inline(described_class.new(key: :wisdom, values: values, secret: true)).at_css(".ds-secret-badge")).not_to be_nil
    expect(render_inline(described_class.new(key: :wisdom, values: values)).at_css(".ds-secret-badge")).to be_nil
  end
end
