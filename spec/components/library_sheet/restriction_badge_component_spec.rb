require "rails_helper"

RSpec.describe RestrictionBadgeComponent, type: :component do
  def badge(**args) = render_inline(described_class.new(**args)).at_css(".ds-restriction")

  def visible(node) = node.css("span").reject { |span| span["class"] == "ds-visually-hidden" }.first.text

  it "says Libre when nothing restricts" do
    node = badge

    expect(visible(node)).to eq("Libre")
    expect(node.text).to include("aucune restriction")
  end

  it "lists the names when there are two or fewer" do
    expect(visible(badge(races: [ "Elfe", "Demi-elfe" ]))).to eq("Elfe, Demi-elfe")
    expect(visible(badge(jobs: [ "Rôdeur" ]))).to eq("Rôdeur")
  end

  it "counts the names when there are more" do
    expect(visible(badge(jobs: %w[A B C D]))).to eq("4 métiers")
    expect(visible(badge(races: %w[A B C]))).to eq("3 races")
  end

  it "writes Races · Métiers when both lists are set, and states the OR rule in the accessible name" do
    node = badge(races: [ "Elfe" ], jobs: [ "Rôdeur", "Barde" ])

    expect(visible(node)).to eq("Races · Métiers")
    expect(node.text).to include("réservé aux races Elfe, ou aux métiers Rôdeur, Barde", "l'une des deux conditions suffit")
  end

  it "starts its accessible name with the visible words (WCAG 2.5.3)" do
    node = badge(races: [ "Elfe", "Demi-elfe" ])

    expect(node.text.squish).to start_with("Elfe, Demi-elfe")
  end

  it "spells the complete list even when the visible text is a count" do
    expect(badge(jobs: %w[Rôdeur Voleur Barde Moine]).text).to include("Rôdeur, Voleur, Barde, Moine")
  end
end
