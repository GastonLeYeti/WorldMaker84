require "rails_helper"

RSpec.describe "Sheet creation components", type: :component do
  describe SignedNumber do
    it "writes the sign, the typographic minus and a bare zero" do
      expect([ 3, 0, -1 ].map { |value| described_class.call(value) }).to eq([ "+3", "0", "−1" ])
    end
  end

  describe ModifierChipComponent do
    it "tones a bonus and a malus and writes the sign in the text" do
      bonus = render_inline(described_class.new(label: "Dextérité", value: 3))
      malus = render_inline(described_class.new(label: "Charisme", value: -1))

      expect(bonus.at_css(".ds-chip--bonus").text).to eq("Dextérité +3")
      expect(malus.at_css(".ds-chip--malus").text).to eq("Charisme −1")
    end

    it "renders nothing for a null modifier" do
      expect(render_inline(described_class.new(label: "Force", value: 0)).to_html).to be_blank
    end
  end

  describe OriginBadgeComponent do
    it "names the source universe, and renders nothing without one" do
      expect(render_inline(described_class.new(universe: Universe.new(name: "Brumeval"))).text).to include("Brumeval")
      expect(render_inline(described_class.new(universe: nil)).to_html).to be_blank
    end
  end

  describe CreationStepperComponent do
    it "announces only the current step, links the reachable ones and leaves the others as text" do
      page = render_inline(described_class.new(current: 2, links: { 1 => "/one", 2 => "/two" }))

      expect(page.css("[aria-current='step']").map { |node| node.text.squish }).to eq([ "2Métier" ])
      expect(page.css("a").map { |link| link["href"] }).to eq([ "/one" ])
      expect(page.css("li").size).to eq(4)
    end
  end
end
