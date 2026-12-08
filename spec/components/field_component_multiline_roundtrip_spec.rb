require "rails_helper"

# Non-regression (Trello JudvG6JI): a multiline FieldComponent must hand back to
# the browser exactly the value it was given. The HTML5 parser drops the single
# line break that may follow <textarea>, so the DOM value is read with
# Nokogiri::HTML5, like a browser would.
RSpec.describe FieldComponent, "multiline round trip", type: :component do
  # Raw HTML as the server sends it: render_inline re-serializes through an
  # HTML4 parser, which would itself drop the line break under test.
  def rendered(value)
    described_class.new(name: "party[pitch]", id: "pitch", label: "Pitch", multiline: true, value: value)
                   .render_in(vc_test_controller.view_context)
  end

  def dom_value(html) = Nokogiri::HTML5.fragment(html).at_css("textarea")&.text

  def dom_label(html) = Nokogiri::HTML5.fragment(html).at_css("label[for='pitch']")&.text

  [ "Une brume…", "\nUne brume…", "\n\nUne brume…", "Une brume…\n", "ligne 1\nligne 2\r\nligne 3", " espace en tête", "<script>alert(1)</script>", "a & b" ].each do |value|
    it "gives the browser a textarea whose value is strictly #{value.inspect}" do
      expect(dom_value(rendered(value))).to eq(value.gsub("\r\n", "\n"))
    end
  end

  it "keeps the value after repeated render and read cycles (no line break accumulates)" do
    value = "\nUne brume…"
    3.times { value = dom_value(rendered(value)) }

    expect(value).to eq("\nUne brume…")
  end

  it "renders a nil value as an empty textarea" do
    expect(dom_value(rendered(nil))).to eq("")
  end

  it "renders a markup value escaped, with no element created inside the field" do
    html = rendered("<script>alert(1)</script>")

    expect(html).not_to include("<script>")
    expect(Nokogiri::HTML5.fragment(html).css("script")).to be_empty
  end

  it "keeps the textarea linked to its label" do
    html = rendered("x")

    expect(dom_label(html)).to eq("Pitch")
    expect(Nokogiri::HTML5.fragment(html).at_css("textarea")["id"]).to eq("pitch")
  end
end
