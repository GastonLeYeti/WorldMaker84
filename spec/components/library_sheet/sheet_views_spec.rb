require "rails_helper"

RSpec.describe "Sheet list, carousel and browser", type: :component do
  let(:summary) { VitalsCardComponent::Summary }
  let(:summaries) do
    [ summary.new(name: "Nora", subtitle: "Elfe · Rôdeur", hp: 18, hp_max: 20, defense: 14, initiative: 3),
      summary.new(name: "Ilan", subtitle: "Nain · Forgeron", hp: 9, hp_max: 20, hp_state: :wounded, defense: 16, initiative: -1) ]
  end

  describe SheetListComponent do
    it "shows one row per sheet with hit points, state, defense and initiative" do
      node = render_inline(described_class.new(summaries: summaries))
      rows = node.css("tbody tr")

      expect(node.css("thead th").map(&:text)).to eq([ "Personnage", "PV", "Défense", "Initiative" ])
      expect(rows.size).to eq(2)
      expect(rows.last.text).to include("Ilan", "9 / 20", "Blessé", "16", "−1")
      expect(rows.first.at_css(".ds-status-badge")).to be_nil
      expect(rows.first.at_css("[role=progressbar]")).not_to be_nil
    end

    it "shows an empty state without sheets" do
      expect(render_inline(described_class.new(summaries: [])).at_css(".ds-state--empty")).not_to be_nil
    end
  end

  describe SheetCarouselComponent do
    it "puts one vitals card per slide in a named focusable region, with previous and next buttons" do
      node = render_inline(described_class.new(summaries: summaries))

      expect(node.css(".ds-sheet-carousel__slide").size).to eq(2)
      expect(node.at_css("[role=region]")["tabindex"]).to eq("0")
      expect(node.css("button").map { |button| button["aria-label"] }).to eq([ "Fiche précédente", "Fiche suivante" ])
    end

    it "shows an empty state without sheets" do
      expect(render_inline(described_class.new(summaries: [])).at_css(".ds-state--empty")).not_to be_nil
    end
  end

  describe SheetBrowserComponent do
    subject(:node) { render_inline(described_class.new(summaries: summaries)) }

    it "shows the compact list by default and keeps the carousel hidden" do
      expect(node.at_css("[data-view=list]")["hidden"]).to be_nil
      expect(node.at_css("[data-view=carousel]")["hidden"]).not_to be_nil
      expect(node.at_css("[aria-pressed=true]").text).to eq("Liste")
    end

    it "offers the switch as a segmented control remembered locally by the sheet-view controller" do
      root = node.at_css("[data-controller~=sheet-view]")

      expect(node.css(".ds-segmented [aria-pressed]").map(&:text)).to eq([ "Liste", "Carrousel" ])
      expect(root["data-sheet-view-storage-key-value"]).to eq("wm84.sheetView")
      expect(root["data-sheet-view-default-value"]).to eq("list")
    end

    it "stores the choice in the browser, never on the server (controller source)" do
      source = Rails.root.join("app/javascript/controllers/sheet_view_controller.js").read

      expect(source).to include("localStorage")
      expect(source).not_to match(/fetch\(|XMLHttpRequest/)
    end
  end
end
