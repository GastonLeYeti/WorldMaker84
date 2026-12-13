require "rails_helper"

RSpec.describe LoadingStateComponent, type: :component do
  it "is a busy status region made of a skeleton, with a name for assistive technology" do
    node = render_inline(described_class.new(rows: 4)).at_css(".ds-state--loading")

    expect(node["role"]).to eq("status")
    expect(node["aria-busy"]).to eq("true")
    expect(node.css(".ds-skeleton").size).to eq(4)
    expect(node.at_css(".ds-visually-hidden").text).to eq("Chargement en cours")
  end

  it "keeps the number of lines within bounds" do
    expect(render_inline(described_class.new(rows: 99)).css(".ds-skeleton").size).to eq(12)
  end
end
