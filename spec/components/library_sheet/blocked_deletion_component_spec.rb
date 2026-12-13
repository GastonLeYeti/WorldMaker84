require "rails_helper"

RSpec.describe BlockedDeletionComponent, type: :component do
  def render_it(count) = render_inline(described_class.new(name: "Elfe", usage_count: count, delete_url: "/races/1"))

  it "switches the button off and writes the reason when sheets of the party use it" do
    node = render_it(3)
    button = node.at_css("button")

    expect(button["disabled"]).not_to be_nil
    expect(button.text).to eq("Supprimer")
    expect(node.at_css("##{button['aria-describedby']}").text).to include("3 fiches de cette partie")
  end

  it "uses the singular for one sheet" do
    expect(render_it(1).text).to include("1 fiche de cette partie")
  end

  it "offers a real delete form when nothing uses it" do
    node = render_it(0)

    expect(node.at_css("form")["action"]).to eq("/races/1")
    expect(node.at_css("input[name=_method]")["value"]).to eq("delete")
    expect(node.at_css("button")["disabled"]).to be_nil
    expect(node.text).to include("la suppression est possible")
  end

  it "names the entry in the accessible name, which starts with the visible word" do
    label = render_it(0).at_css("button")["aria-label"]

    expect(label).to eq("Supprimer Elfe")
  end

  it "only speaks of the current party, never a platform count" do
    expect(render_it(2).text).not_to match(/plateforme|autres parties/)
  end
end
