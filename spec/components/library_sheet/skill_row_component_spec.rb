require "rails_helper"

RSpec.describe SkillRowComponent, type: :component do
  { race: "Raciale", job: "Métier", bonus: "Bonus" }.each do |origin, word|
    it "writes the #{word} origin badge" do
      node = render_inline(described_class.new(name: "Furtivité", origin: origin))

      expect(node.at_css(".ds-list-row__title").text).to eq("Furtivité")
      expect(node.at_css(".ds-chip").text).to eq(word)
    end
  end

  it "lists who took a skill of the read-only pool, without origin badge" do
    node = render_inline(described_class.new(name: "Perception", holders: %w[Nora Ilan]))

    expect(node.at_css(".ds-chip")).to be_nil
    expect(node.at_css(".ds-list-row__detail").text).to eq("Prise par Nora et Ilan")
  end

  it "says no sheet has it" do
    expect(render_inline(described_class.new(name: "Diplomatie", holders: [])).at_css(".ds-list-row__detail").text).to eq("Aucune fiche")
  end

  it "rejects an unknown origin" do
    expect { described_class.new(name: "x", origin: :guild) }.to raise_error(ArgumentError)
  end
end
