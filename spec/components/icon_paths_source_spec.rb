require "rails_helper"

# The Rails icons and the React icons of the island draw from one file.
RSpec.describe "Icon paths source" do
  let(:source) { JSON.parse(Rails.root.join("app/frontend/lib/icon_paths.json").read) }
  let(:react_icon) { Rails.root.join("app/frontend/components/combat/Icon.jsx").read }

  it "is the file IconComponent reads" do
    expect(IconComponent::PATHS.transform_keys(&:to_s)).to eq(source)
  end

  it "is the file the React icon imports, with no path copied into it" do
    expect(react_icon).to include('from "../../lib/icon_paths.json"')
    expect(react_icon).not_to match(/"M\d/)
  end

  it "holds the glyphs of the combat components" do
    expect(source.keys).to include(*%w[arrow_up arrow_down undo redo terrain wall city building start eraser])
  end

  it "keeps the rendering of an existing icon" do
    html = ApplicationController.render(IconComponent.new(name: :plus), layout: false)
    expect(html).to include('<path d="M12 5v14"').and include('<path d="M5 12h14"')
  end
end
