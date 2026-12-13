require "rails_helper"

RSpec.describe CreatureCardComponent, type: :component do
  def creature(**overrides)
    described_class::Creature.new(name: "Loup", rarity: :common, hp: 28, behavior: "Chasse en meute.",
                                  characteristics: { strength: 12, dexterity: 15, constitution: 12, intelligence: 3, wisdom: 12, charisma: 6 }, **overrides)
  end

  it "shows the six characteristics, the hit points, the rarity and the behaviour" do
    node = render_inline(described_class.new(creature: creature))

    expect(node.css(".ds-creature__stat").size).to eq(7)
    expect(node.text).to include("Force", "15", "28", "Commun", "Chasse en meute.")
    expect(node.at_css(".ds-rarity-badge")).not_to be_nil
  end

  it "adds the secret badge only for a creature hidden from the players" do
    expect(render_inline(described_class.new(creature: creature(hidden: true))).at_css(".ds-secret-badge").text).to include("Cachée des joueurs")
    expect(render_inline(described_class.new(creature: creature)).at_css(".ds-secret-badge")).to be_nil
  end

  it "says when it is a modified copy" do
    expect(render_inline(described_class.new(creature: creature(modified_copy: true))).text).to include("Copie modifiée")
  end

  it "is an article named by the creature" do
    node = render_inline(described_class.new(creature: creature)).at_css("article")

    expect(node["aria-labelledby"]).to eq(node.at_css("h3")["id"])
  end
end
