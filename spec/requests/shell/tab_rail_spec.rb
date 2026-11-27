require "rails_helper"

# Acceptance (ticket "Implémenter le rail de marque-pages (TabRail) et le shell
# à onglets"): tab sets per role, Combat disabled outside combat mode, ARIA of
# the rail, demonstration page. Contract: spec/support/shell_helpers.rb.
RSpec.describe "TabRail", type: :request do
  include ShellHelpers

  let(:gm_labels) { [ "Carte", "Combat", "Fiches", "Dés", :separator, "PNJ", "Armes", "Univers", "Partie" ] }

  def labels_of(rail)
    rail.css("[data-tab-key], [data-tab-separator]").map { |node| node["data-tab-separator"] ? :separator : accessible_name(node) }
  end

  around do |example|
    snapshot = TabRegistry.snapshot
    example.run
  ensure
    TabRegistry.restore(snapshot) if snapshot
  end

  describe "the demonstration page, section « Rail d'onglets » (development and test only)" do
    before { get "/design-system" }

    it "shows one gm rail with combat mode off, one gm rail with combat mode on, and one player rail" do
      expect(response).to have_http_status(:ok)
      expect(rail_for("gm", combat_mode: false)).not_to be_nil
      expect(rail_for("gm", combat_mode: true)).not_to be_nil
      expect(rail_for("player")).not_to be_nil
    end

    it "lists for the game master exactly Carte, Combat, Fiches, Dés, a separator, PNJ, Armes, Univers, Partie" do
      expect(labels_of(rail_for("gm", combat_mode: false))).to eq(gm_labels)
      expect(rail_sequence(rail_for("gm", combat_mode: false))).to eq([ *%w[map combat sheets dice], :separator, *%w[npcs weapons universe party] ])
    end

    it "lists for the player exactly Carte, Ma fiche, PNJ rencontrés, Bible, Dés, Partie, with no separator" do
      expect(labels_of(rail_for("player"))).to eq([ "Carte", "Ma fiche", "PNJ rencontrés", "Bible", "Dés", "Partie" ])
      expect(rail_sequence(rail_for("player"))).to eq(ShellHelpers::PLAYER_KEYS)
    end

    it "takes every label from config/locales/fr.yml (shell.tabs.<key>)" do
      %w[gm player].each do |role|
        tab_nodes(rail_for(role)).each do |tab|
          expect(accessible_name(tab)).to eq(I18n.t("shell.tabs.#{tab['data-tab-key']}", locale: :fr))
        end
      end
    end

    it "shows the complete registry, delivered pages or not, even a test entry without a page" do
      TabRegistry.register(key: :probe_unshipped, icon: :lock, color: :npc, roles: %i[gm], group: :admin, label: "Probe unshipped", page: nil)
      get "/design-system"

      expect(tab_nodes(rail_for("gm", combat_mode: false)).map { |tab| tab["data-tab-key"] }).to include("probe_unshipped")
      expect(tab_nodes(rail_for("player")).map { |tab| tab["data-tab-key"] }).not_to include("probe_unshipped")
    end
  end

  describe "the registry" do
    it "lists the eight game master entries and the six player entries, in order, with two groups for the game master" do
      expect(TabRegistry.tabs_for(:gm).map { |tab| tab.key.to_s }).to eq(ShellHelpers::GM_KEYS)
      expect(TabRegistry.tabs_for(:gm).map(&:group)).to eq(%i[play play play play admin admin admin admin])
      expect(TabRegistry.tabs_for(:player).map { |tab| tab.key.to_s }).to eq(ShellHelpers::PLAYER_KEYS)
    end

    it "gives each entry a colour that exists as a --color-tab-<name> token" do
      tokens = Rails.root.glob("app/assets/stylesheets/**/*.css").map(&:read).join("\n")

      (TabRegistry.tabs_for(:gm) + TabRegistry.tabs_for(:player)).each do |tab|
        expect(tokens).to include("--color-tab-#{tab.color}:")
      end
    end

    it "keeps the same registry after a snapshot and restore" do
      snapshot = TabRegistry.snapshot
      TabRegistry.register(key: :probe_open, icon: :lock, color: :map, roles: %i[gm], group: :play, label: "Probe", page: nil)
      TabRegistry.restore(snapshot)

      expect(TabRegistry.tabs_for(:gm).map { |tab| tab.key.to_s }).to eq(ShellHelpers::GM_KEYS)
    end
  end

  describe "the Combat tab of a game master rail" do
    def combat(mode) = tab_node(render_rail(role: "gm", combat_mode: mode, delivered_only: false), "combat")

    it "is present, disabled and opens no page when combat mode is off" do
      tab = combat(false)

      expect(tab).not_to be_nil
      expect(tab["aria-disabled"]).to eq("true")
      expect(tab["href"]).to be_blank
      expect(tab["type"]).not_to eq("submit")
    end

    it "is enabled and navigable when combat mode is on" do
      tab = combat(true)

      expect(tab).not_to be_nil
      expect(tab["aria-disabled"]).not_to eq("true")
      expect(tab.name == "a" ? tab.key?("href") : tab.name == "button").to be(true)
    end

    it "is never absent from a game master rail, in both modes" do
      [ false, true ].each do |mode|
        rail = render_rail(role: "gm", combat_mode: mode, delivered_only: false)

        expect(tab_node(rail, "combat")).not_to be_nil
      end
    end

    it "is not part of a player rail" do
      expect(tab_node(render_rail(role: "player", delivered_only: false), "combat")).to be_nil
    end

    it "defaults to combat mode off" do
      expect(render_rail(role: "gm", delivered_only: false).at_css("[data-tab-rail]")["data-combat-mode"]).to eq("false")
    end
  end

  describe "the ARIA of a rail with an active tab" do
    let(:rail) { render_rail(role: "gm", active: :map, delivered_only: false) }

    it "marks the active tab alone with aria-current=page" do
      current = tab_nodes(rail).select { |tab| tab["aria-current"] == "page" }

      expect(current.map { |tab| tab["data-tab-key"] }).to eq([ "map" ])
    end

    it "gives each tab, as accessible name, its label from config/locales/fr.yml" do
      tab_nodes(rail).each do |tab|
        expect(accessible_name(tab)).to eq(I18n.t("shell.tabs.#{tab['data-tab-key']}", locale: :fr))
      end
    end

    it "makes every icon decorative (aria-hidden), never the only carrier of the name" do
      tab_nodes(rail).each do |tab|
        expect(tab.css("svg")).not_to be_empty
        expect(tab.css("svg").map { |svg| svg["aria-hidden"] }).to all(eq("true"))
        expect(tab.css("svg title")).to be_empty
        expect(accessible_name(tab)).to be_present
      end
    end

    it "makes every tab a link or a button reachable from the keyboard (the disabled Combat tab excepted)" do
      tab_nodes(rail).reject { |tab| tab["aria-disabled"] == "true" }.each do |tab|
        expect(tab.name).to be_in(%w[a button])
        expect(tab["tabindex"]).not_to eq("-1")
        expect(tab.name == "a" ? tab.key?("href") : true).to be(true)
      end
    end

    it "has no active tab at all when none is given" do
      plain = render_rail(role: "player", delivered_only: false)

      expect(plain.css("[aria-current]")).to be_empty
    end
  end
end
