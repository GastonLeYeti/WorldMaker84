require "rails_helper"

# Acceptance (ticket "Implémenter le rail de marque-pages (TabRail) et le shell
# à onglets", criterion on literal values): the rail reads its colours from the
# tokens and its labels from config/locales/fr.yml.
RSpec.describe "TabRail: design system and locale usage", type: :request do
  let(:rail_sources) do
    Rails.root.glob("app/{components,models,controllers,views}/**/*").select(&:file?).select do |file|
      file.to_s.match?(/tab_rail|tab_registry|party_shell|layouts\/party_shell/)
    end
  end
  let(:rail_stylesheets) { Rails.root.glob("app/{assets/stylesheets,frontend}/**/*.css").select { |file| file.read.match?(/tab-rail|tab_rail|ds-tab/) } }

  it "has the rail component, the registry and the shell layout" do
    expect(defined?(TabRailComponent)).to be_truthy
    expect(defined?(TabRegistry)).to be_truthy
    expect(Rails.root.join("app/views/layouts/party_shell.html.erb")).to exist
  end

  it "has no literal colour, style attribute or font-family in the components, registry, controller and layout" do
    expect(rail_sources).not_to be_empty
    expect(rail_sources.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|\sstyle=|font-family/) }.map(&:to_s)).to be_empty
  end

  it "has no literal colour outside the token declarations in the stylesheets of the rail, and reads the tab colours through var(--color-tab-…)" do
    expect(rail_stylesheets).not_to be_empty
    rail_stylesheets.reject { |file| file.read.include?(":root") }.each do |file|
      expect(file.read).not_to match(/#[0-9a-fA-F]{6}\b|\brgba?\(/)
    end
    expect(rail_stylesheets.map(&:read).join).to match(/var\(--color-tab-/)
  end

  it "has no interface label written in the code: the labels of the tabs live in config/locales/fr.yml" do
    labels = /["'](Carte|Combat|Fiches|Dés|PNJ|Armes|Univers|Partie|Ma fiche|PNJ rencontrés|Bible)["']/

    expect(rail_sources.select { |file| file.read.match?(labels) }.map(&:to_s)).to be_empty
    fr = YAML.load_file(Rails.root.join("config/locales/fr.yml")).dig("fr", "shell", "tabs")
    expect(fr.values).to include("Carte", "Combat", "Fiches", "Dés", "PNJ", "Armes", "Univers", "Partie", "Ma fiche", "PNJ rencontrés", "Bible")
  end
end
