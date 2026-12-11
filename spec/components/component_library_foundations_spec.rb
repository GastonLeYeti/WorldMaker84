require "rails_helper"

# Developer tests of the foundations of the component library: secret badge,
# rarity badge, pawn, choice tile and the shared tone vocabulary.
RSpec.describe "Component library foundations", type: :component do
  describe SecretBadgeComponent do
    subject(:node) { render_inline(described_class.new).at_css(".ds-secret-badge") }

    it "shows a word and a crossed-out eye, and names itself completely" do
      expect(node.text.squish).to eq("Secret, visible du MJ seulement")
      expect(node.at_css("svg.ds-icon")).not_to be_nil
      expect(node.at_css(".ds-visually-hidden").text).to include("visible du MJ seulement")
    end

    it "starts its accessible name with the visible word (WCAG 2.5.3)" do
      expect(node.text.squish).to start_with("Secret")
    end

    it "accepts another visible word" do
      expect(render_inline(described_class.new(label: "Créature cachée")).text).to start_with("Créature cachée")
    end

    it "is always dashed in moon blue, never filled by another colour (stylesheet)" do
      css = Rails.root.join("app/assets/stylesheets/components.css").read[/\.ds-secret-badge \{.*?\n  \}/m]

      expect(css).to include("outline: 2px dashed var(--c-secret)")
    end
  end

  describe RarityBadgeComponent do
    RarityBadgeComponent::LEVELS.each do |level|
      it "writes the word and draws a pictogram for #{level}" do
        node = render_inline(described_class.new(level: level)).at_css(".ds-rarity-badge")

        expect(node["class"]).to include("ds-rarity-badge--#{level}")
        expect(node.text.strip).to eq(I18n.t("rarity.#{level}"))
        expect(node.at_css("svg.ds-icon")).not_to be_nil
      end
    end

    it "gives each level its own pictogram" do
      icons = RarityBadgeComponent::LEVELS.map { |level| IconComponent::PATHS.fetch(:"rarity_#{level}") }

      expect(icons.uniq.size).to eq(5)
    end

    it "rejects an unknown level" do
      expect { described_class.new(level: :mythic) }.to raise_error(ArgumentError)
    end
  end

  describe PawnComponent do
    it "draws a disc, a diamond and a hexagon from the shared shape file" do
      expect(render_inline(described_class.new(kind: :player, initial: "n")).css("circle")).not_to be_empty
      expect(render_inline(described_class.new(kind: :npc)).at_css("polygon")["points"].split.size).to eq(4)
      expect(render_inline(described_class.new(kind: :hostile)).at_css("polygon")["points"].split.size).to eq(6)
    end

    it "prints the initial in capital and hides a decorative pawn from assistive technology" do
      node = render_inline(described_class.new(initial: "nora")).at_css("svg")

      expect(node.at_css("text").text).to eq("N")
      expect(node["aria-hidden"]).to eq("true")
    end

    it "names a pawn that has a label" do
      node = render_inline(described_class.new(initial: "N", label: "Nora, joueuse")).at_css("svg")

      expect(node["role"]).to eq("img")
      expect(node["aria-label"]).to eq("Nora, joueuse")
    end

    it "marks the offline and secret states with a class (dashed edge)" do
      expect(render_inline(described_class.new(state: :offline)).at_css("svg")["class"]).to include("ds-pawn--offline")
      expect(render_inline(described_class.new(state: :secret)).at_css("svg")["class"]).to include("ds-pawn--secret")
    end

    it "rejects an unknown kind or state" do
      expect { described_class.new(kind: :dragon) }.to raise_error(ArgumentError)
      expect { described_class.new(state: :asleep) }.to raise_error(ArgumentError)
    end
  end

  describe ChoiceTileComponent do
    def tile(**options) = render_inline(described_class.new(variant: :row, name: "Discrétion", field: "bonus_skill_id", value: 3, selected: false, **options)).at_css("button")

    it "is a real submit button carrying the field, the value and aria-pressed" do
      expect(tile.attributes.slice("type", "name", "value", "aria-pressed").transform_values(&:value))
        .to eq("type" => "submit", "name" => "bonus_skill_id", "value" => "3", "aria-pressed" => "false")
    end

    it "shows a check mark and the pressed state when selected" do
      node = tile(selected: true)

      expect(node["aria-pressed"]).to eq("true")
      expect(node.at_css(".ds-choice__check svg")).not_to be_nil
    end

    it "is disabled with its reason written in its own text" do
      node = render_inline(described_class.new(variant: :row, name: "Perception", field: "bonus_skill_id", value: 4, selected: false, disabled: true)) { |c| c.with_note { "Déjà acquise" } }.at_css("button")

      expect(node["disabled"]).to be_present
      expect(node.text).to include("Perception", "Déjà acquise")
    end

    it "takes a layout variant, a thumbnail and details" do
      node = render_inline(described_class.new(variant: :media, name: "Valmorne", field: "universe_id", value: "blank", selected: false, compact: true, blank: true)) do |c|
        c.with_media { "M" }
        c.with_detail { "7 races" }
      end.at_css("button")

      expect(node["class"]).to include("ds-choice--media", "ds-choice--compact", "ds-choice--blank")
      expect(node.text).to include("M", "Valmorne", "7 races")
    end

    it "rejects an unknown variant" do
      expect { described_class.new(variant: :huge, name: "x", field: "f", value: 1, selected: false) }.to raise_error(ArgumentError)
    end
  end

  describe "tone vocabulary of ChipComponent and StatusBadgeComponent" do
    it "is the same list for both" do
      expect(StatusBadgeComponent::TONES).to eq(ChipComponent::TONES)
      expect(ChipComponent::TONES).to eq(%i[neutral accent success warning danger])
    end

    it "renders each tone on each component, the neutral one without a modifier class" do
      ChipComponent::TONES.each do |tone|
        chip = render_inline(ChipComponent.new(tone: tone).with_content("x")).at_css(".ds-chip")
        badge = render_inline(StatusBadgeComponent.new(tone: tone).with_content("x")).at_css(".ds-status-badge")

        expect(chip["class"].include?("--#{tone}")).to eq(tone != :neutral)
        expect(badge["class"].include?("--#{tone}")).to eq(tone != :neutral)
      end
    end

    it "no longer knows the former muted tone" do
      expect { StatusBadgeComponent.new(tone: :muted) }.to raise_error(ArgumentError)
    end
  end

  describe "tab tokens" do
    it "defines one --tab-<color> token per colour of the tab registry, and no --color-tab-* remains" do
      tokens = Rails.root.join("app/assets/stylesheets/tokens.css").read
      colors = TabRegistry.snapshot.map(&:color).uniq

      colors.each { |color| expect(tokens).to match(/--tab-#{color}:\s*light-dark\(/) }
      expect(Dir[Rails.root.join("app/**/*.{css,rb,erb}").to_s].select { |f| File.read(f).include?("--color-tab-") }).to be_empty
    end

    it "draws the hue of each tab and keeps the current tab raised" do
      node = render_inline(TabRailComponent.new(role: "gm", party: Party.instantiate("id" => 1), active: :map, delivered_only: false))

      expect(node.css("[data-tab-color]").size).to eq(TabRegistry.tabs_for(:gm).size)
      expect(node.at_css("[data-tab-key=map]")["data-tab-color"]).to eq("map")
    end
  end
end
