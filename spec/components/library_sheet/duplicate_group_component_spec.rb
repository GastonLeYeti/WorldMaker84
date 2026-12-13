require "rails_helper"

RSpec.describe DuplicateGroupComponent, type: :component do
  let(:copies) do
    [ described_class::Copy.new(id: 1, universe: "Brumeval", detail: "Dextérité +2"),
      described_class::Copy.new(id: 2, universe: "Valmorne", detail: "Dextérité +1") ]
  end

  def render_it(**args) = render_inline(described_class.new(name: "Rôdeur", copies: copies, **args))

  it "says the copies were merged" do
    node = render_it(merged: true)

    expect(node.at_css(".ds-status-badge").text.strip).to eq("Fusionnés")
    expect(node.css(".ds-origin-badge").size).to eq(2)
    expect(node.at_css("form")).to be_nil
  end

  it "says the copies stay side by side and tells them apart by origin and detail" do
    node = render_it(merged: false)

    expect(node.at_css(".ds-status-badge").text.strip).to eq("Conservés côte à côte")
    expect(node.text).to include("Brumeval", "Valmorne", "Dextérité +2", "2 copies")
  end

  it "lets the game master rename each copy" do
    node = render_it(merged: false, rename_url: "/universe/entries/:id")

    expect(node.css("form").map { |form| form["action"] }).to eq(%w[/universe/entries/1 /universe/entries/2])
    expect(node.css("label").map(&:text)).to eq([ "Nom de la copie de Brumeval", "Nom de la copie de Valmorne" ])
    expect(node.css("button").map { |button| button["aria-label"] }.first).to eq("Renommer la copie de Brumeval")
  end

  it "offers no rename for a merged group" do
    expect(render_it(merged: true, rename_url: "/x/:id").at_css("form")).to be_nil
  end
end
