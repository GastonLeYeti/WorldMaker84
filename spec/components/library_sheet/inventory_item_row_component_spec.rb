require "rails_helper"

RSpec.describe InventoryItemRowComponent, type: :component do
  def row(**args) = render_inline(described_class.new(name: "Arc long", **args))

  it "offers « Retirer » for an equipped object, named after it" do
    node = row(equipped: true, toggle_url: "/items/1")

    expect(node.at_css(".ds-status-badge").text.strip).to eq("Équipé")
    button = node.at_css("form button")
    expect(button.text).to eq("Retirer")
    expect(button["aria-label"]).to eq("Retirer Arc long")
    expect(node.at_css("form")["action"]).to eq("/items/1")
  end

  it "offers « Équiper » for an object in the bag" do
    node = row(equipped: false, toggle_url: "/items/1")

    expect(node.at_css(".ds-status-badge").text.strip).to eq("Dans le sac")
    expect(node.at_css("form button").text).to eq("Équiper")
  end

  it "replaces « Équiper » by the reason when the restriction forbids it" do
    node = row(equipped: false, toggle_url: "/items/1", blocked_reason: "réservé aux Elfes")

    expect(node.at_css("button")).to be_nil
    expect(node.at_css(".ds-inventory-item__blocked").text).to eq("Non équipable : réservé aux Elfes")
  end

  it "has no slot concept: equipped or in the bag, nothing else" do
    expect(row(equipped: true).css("[data-slot], .ds-inventory-item__slot")).to be_empty
  end

  it "shows the detail and the restriction slot, and no control without url" do
    node = render_inline(described_class.new(name: "Cape", equipped: false, detail: "Vision +1")) { |item| item.with_restriction { "Libre" } }

    expect(node.at_css(".ds-list-row__detail").text).to eq("Vision +1")
    expect(node.text).to include("Libre")
    expect(node.at_css("button")).to be_nil
  end
end
