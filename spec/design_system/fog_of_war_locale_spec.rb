require "rails_helper"

# Acceptance (fog of war), rule 7: the text that gives the three states of the
# cells to assistive technologies lives in config/locales/fr.yml and reaches
# the map island of the players with its other texts (contract:
# app/frontend/components/MapIsland.fog.test.jsx, `labels.fog_summary`).
RSpec.describe "Fog of war: text of the accessible summary" do
  let(:summary) { I18n.t("map_tabs.show.island.fog_summary", locale: :fr, default: nil) }

  it "is a French text of map_tabs.show.island" do
    expect(summary).to be_a(String)
    expect(summary).not_to be_empty
  end

  it "holds the three counts: %{visible}, %{seen} and %{unseen}" do
    expect(summary).to include("%{visible}", "%{seen}", "%{unseen}")
  end
end
