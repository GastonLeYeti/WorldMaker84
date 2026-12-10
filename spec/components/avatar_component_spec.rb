require "rails_helper"

# Developer tests of the generated avatar (initials, tint, robustness).
RSpec.describe AvatarComponent, type: :component do
  def avatar(pseudo, **options) = render_inline(described_class.new(pseudo: pseudo, **options)).at_css("[data-avatar]")

  it "is a decorative, non-interactive element" do
    node = avatar("Gaston")

    expect(node["aria-hidden"]).to eq("true")
    expect(node.name).to eq("span")
    expect(node["tabindex"]).to be_nil
  end

  {
    "Gaston" => "GA", "élodie" => "ÉL", "É" => "É", "42" => "42", "x_y" => "XY",
    "Mira Bel" => "MB", "  " => "?", "👩‍🚀rock" => "👩‍🚀R"
  }.each do |pseudo, initials|
    it "derives « #{initials} » from « #{pseudo} »" do
      expect(avatar(pseudo).text).to eq(initials)
    end
  end

  it "keeps the same tone for the same pseudo, whatever its case" do
    expect(avatar("Gaston")["class"]).to eq(avatar("gaston")["class"])
  end

  it "uses design system tones only" do
    classes = %w[Gaston Mira Zoé Bob Léa Ana].map { |pseudo| avatar(pseudo)["class"] }

    expect(classes.join(" ").scan(/ds-avatar--(\w+)/).flatten.uniq - %w[md lg neutral accent success]).to be_empty
  end

  it "rejects an unknown size" do
    expect { described_class.new(pseudo: "Gaston", size: :xl) }.to raise_error(ArgumentError, /size/)
  end
end
