require "rails_helper"

RSpec.describe NpcMetListComponent, type: :component do
  let(:npc) { described_class::Npc }

  it "lists the NPCs met with the viewer's own note" do
    node = render_inline(described_class.new(npcs: [ npc.new(name: "Orwen", description: "Aubergiste.", note: "Doit 3 pièces."), npc.new(name: "Vael", description: "Guérisseuse.") ]))
    items = node.css("li")

    expect(items.size).to eq(2)
    expect(items.first.text).to include("Orwen", "Aubergiste.", "Doit 3 pièces.")
    expect(items.last.text).to include("Aucune note")
    expect(items.first.at_css("svg.ds-pawn--npc")).not_to be_nil
  end

  it "shows an empty state with its next step when no NPC was met" do
    node = render_inline(described_class.new(npcs: []))

    expect(node.at_css(".ds-state--empty").text).to include("Aucun PNJ rencontré")
    expect(node.at_css("ul")).to be_nil
  end
end
