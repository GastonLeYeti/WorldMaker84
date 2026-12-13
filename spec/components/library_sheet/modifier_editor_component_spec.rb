require "rails_helper"

RSpec.describe ModifierEditorComponent, type: :component do
  let(:values) { { strength: 3, dexterity: -1, constitution: 0, intelligence: 0, wisdom: 0, charisma: 0 } }

  def render_it(**args) = render_inline(described_class.new(name: "Forgeron", values: values, url: "/jobs/1", **args))

  it "renders six distinct labelled number fields" do
    node = render_it
    inputs = node.css("input[type=number]")

    expect(inputs.map { |input| input["name"] }).to eq(%w[strength dexterity constitution intelligence wisdom charisma].map { |key| "modifiers[#{key}]" })
    expect(node.css("label").map(&:text)).to eq(%w[Force Dextérité Constitution Intelligence Sagesse Charisme])
    expect(inputs.first["value"]).to eq("3")
    expect(inputs[1]["value"]).to eq("-1")
  end

  it "groups them in a fieldset named after the entry" do
    expect(render_it.at_css("fieldset legend").text).to eq("Modificateurs de Forgeron")
  end

  it "warns that sheets will be recalculated when the entry is used" do
    expect(render_it(recalculated_count: 4).at_css("[role=status]").text.squish).to eq("4 fiches seront recalculées")
    expect(render_it(recalculated_count: 1).at_css("[role=status]").text.squish).to eq("1 fiche sera recalculée")
  end

  it "shows no warning when no sheet uses it" do
    expect(render_it.at_css("[role=status]")).to be_nil
  end

  it "ties a server error to its field" do
    node = render_it(errors: { strength: "Hors limites." })
    input = node.at_css("input[name='modifiers[strength]']")

    expect(input["aria-invalid"]).to eq("true")
    expect(node.at_css("##{input['id']}-error").text).to eq("Hors limites.")
  end
end
