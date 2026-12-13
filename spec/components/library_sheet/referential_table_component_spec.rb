require "rails_helper"

RSpec.describe ReferentialTableComponent, type: :component do
  let(:row) { described_class::Row }
  let(:rows) do
    [ row.new(name: "Elfe", modifiers: [ [ "Dextérité", 2 ], [ "Force", -1 ] ], own_skill: "Vision nocturne", usage: 3, selected: true, edit_url: "/races/1"),
      row.new(name: "Nain", modifiers: [], own_skill: "Résistance", usage: 0) ]
  end

  def render_it(**args) = render_inline(described_class.new(rows: rows, caption: "Races", **args))

  it "renders a captioned table with its four columns and the modifiers as chips" do
    node = render_it

    expect(node.at_css("caption").text).to eq("Races")
    expect(node.css("thead th").map { |th| th.text.squish }).to eq([ "Nom", "Modificateurs", "Compétence propre", "Usage" ])
    expect(node.css("tbody tr").first.css(".ds-chip").map(&:text)).to eq([ "Dextérité +2", "Force −1" ])
  end

  it "counts usage in the current party only" do
    texts = render_it.css("tbody tr td.ds-tabular").map(&:text)

    expect(texts).to eq([ "3 fiches", "Aucune fiche" ])
  end

  it "marks the selected row and links its name to the editor" do
    node = render_it

    expect(node.at_css("tr.ds-referential__row--selected")).not_to be_nil
    expect(node.at_css("a.ds-referential__edit")["aria-current"]).to eq("true")
  end

  it "makes sortable columns links and announces the sorted one" do
    node = render_it(sort: :name, sort_urls: { name: "/races?sort=name", usage: "/races?sort=usage" })

    expect(node.at_css("th[aria-sort=ascending] a")["href"]).to eq("/races?sort=name")
    expect(node.at_css("th[aria-sort=none] a")["aria-label"]).to eq("Trier par Usage")
  end

  it "shows the editor under the list" do
    node = render_inline(described_class.new(rows: rows, caption: "Races")) { |table| table.with_editor { "EDITEUR" } }

    expect(node.at_css(".ds-referential__editor").text).to eq("EDITEUR")
  end

  it "shows the empty, loading and error states" do
    expect(render_inline(described_class.new(rows: [], caption: "x")).at_css(".ds-state--empty")).not_to be_nil
    expect(render_inline(described_class.new(rows: [], caption: "x", state: :loading)).at_css("[aria-busy=true]")).not_to be_nil
    expect(render_inline(described_class.new(rows: [], caption: "x", state: :error, retry_url: "/r")).at_css("[role=alert] a[href='/r']")).not_to be_nil
  end
end
