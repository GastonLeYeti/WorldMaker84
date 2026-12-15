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

  describe "weapons variant" do
    let(:weapons) do
      [ described_class::WeaponRow.new(name: "Lame elfique", rarity: :rare, damage: "1d8 + 2", races: [ "Elfe" ], jobs: [ "Rôdeur" ], selected: true, edit_url: "/armories/1"),
        described_class::WeaponRow.new(name: "Dague", rarity: :common, damage: "1d4") ]
    end

    def render_weapons = render_inline(described_class.new(rows: weapons, caption: "Armes", kind: :weapon))

    it "renders the rarity, damage and restriction columns" do
      node = render_weapons

      expect(node.css("thead th").map { |th| th.text.squish }).to eq([ "Nom", "Rareté", "Dégâts", "Restriction" ])
      expect(node.at_css("caption").text).to eq("Armes")
    end

    it "writes the rarity, the damage and the restriction of each weapon" do
      rows = render_weapons.css("tbody tr")

      expect(rows.first.at_css(".ds-rarity-badge--rare").text).to include("Rare")
      expect(rows.first.css("td")[1].text).to eq("1d8 + 2")
      expect(rows.first.at_css(".ds-restriction").text).to include("Races · Métiers")
      expect(rows.last.at_css(".ds-restriction--free")).not_to be_nil
    end

    it "marks the selected weapon and links its name" do
      expect(render_weapons.at_css("tr.ds-referential__row--selected a.ds-referential__edit").text).to eq("Lame elfique")
    end

    it "refuses an unknown kind" do
      expect { described_class.new(rows: [], caption: "x", kind: :spell) }.to raise_error(ArgumentError)
    end
  end
end
