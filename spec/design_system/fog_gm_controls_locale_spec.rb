require "rails_helper"

# Acceptance (game master settings of the fog), rule 4: the texts of the
# controls of the Carte tab live in config/locales/fr.yml, under
# map_tabs.show.island.fog_controls, and reach the island of the game master
# with its other texts (contract: app/frontend/components/MapIsland.fogControls.test.jsx).
RSpec.describe "Game master settings of the fog: texts of the controls" do
  def text(key) = I18n.t("map_tabs.show.island.fog_controls.#{key}", locale: :fr, default: nil)

  it "labels the switch « Mémoire du brouillard »" do
    expect(text(:memory)).to eq("Mémoire du brouillard")
  end

  %i[vision_title base skill items adjustment total failed].each do |key|
    it "has a French text for #{key}" do
      expect(text(key)).to be_a(String)
      expect(text(key)).not_to be_empty
    end
  end

  %i[increase decrease].each do |key|
    it "names the character in the #{key} button (%{name})" do
      expect(text(key)).to include("%{name}")
    end
  end
end
