require "rails_helper"

RSpec.describe VitalsCardComponent, type: :component do
  def summary(**overrides)
    described_class::Summary.new(name: "Nora", subtitle: "Elfe · Rôdeur", hp: 18, hp_max: 20, defense: 14, initiative: 3, **overrides)
  end

  it "shows the figures of the server without a state when healthy" do
    node = render_inline(described_class.new(summary: summary))

    expect(node.text).to include("Nora", "Elfe · Rôdeur", "18 / 20", "14", "+3", "d20 + Dextérité")
    expect(node.at_css(".ds-status-badge")).to be_nil
    expect(node.at_css("[role=progressbar]")["aria-valuenow"]).to eq("18")
  end

  { wounded: [ "Blessé", "warning" ], critical: [ "Critique", "danger" ], down: [ "À terre", "danger" ] }.each do |state, (word, tone)|
    it "writes #{word} for the #{state} state, as given by the server" do
      node = render_inline(described_class.new(summary: summary(hp: 2, hp_state: state)))

      expect(node.at_css(".ds-status-badge").text.strip).to eq(word)
      expect(node.at_css(".ds-status-badge")["class"]).to include("ds-status-badge--#{tone}")
    end
  end

  it "does not derive the state from the hit points" do
    node = render_inline(described_class.new(summary: summary(hp: 1, hp_max: 20)))

    expect(node.at_css(".ds-status-badge")).to be_nil
  end

  it "is an article named by the character" do
    node = render_inline(described_class.new(summary: summary)).at_css("article")

    expect(node["aria-labelledby"]).to eq(node.at_css("h3")["id"])
  end
end
