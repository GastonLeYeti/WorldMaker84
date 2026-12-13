require "rails_helper"

RSpec.describe BearerStatusComponent, type: :component do
  it "is a mere signal for a bearer that no longer meets the restriction" do
    node = render_inline(described_class.new(bearer: "Ilan", compliant: false))

    expect(node.text).to include("Ilan porte cet objet", "Ne remplit plus la restriction", "le MJ décide")
    expect(node.css("button, a, form")).to be_empty
  end

  it "shows a compliant bearer without the note" do
    node = render_inline(described_class.new(bearer: "Nora", compliant: true))

    expect(node.text).to include("Conforme à la restriction")
    expect(node.text).not_to include("le MJ décide")
  end
end
