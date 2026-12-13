require "rails_helper"

RSpec.describe EmptyStateComponent, type: :component do
  it "writes a sentence and the next action" do
    node = render_inline(described_class.new(title: "Aucune partie", hint: "Créez-en une.")) { |state| state.with_action { "Créer" } }

    expect(node.at_css(".ds-state__title").text).to eq("Aucune partie")
    expect(node.at_css(".ds-state__hint").text).to eq("Créez-en une.")
    expect(node.at_css(".ds-state__action").text).to eq("Créer")
  end

  it "omits the hint and the action when there are none" do
    node = render_inline(described_class.new(title: "Vide"))

    expect(node.css(".ds-state__hint, .ds-state__action")).to be_empty
  end
end
