require "rails_helper"

# Developer tests of the party card of the dashboard: markup contract (the
# acceptance of the screen is spec/requests/dashboard/dashboard_screen_spec.rb).
RSpec.describe PartyCardComponent, type: :component do
  def party(status: "ready", name: "Les Cendres de Valmorne")
    Party.instantiate("id" => 7, "name" => name, "status" => status)
  end

  it "links the game master to the game master's « Partie » tab and a player to the player's one" do
    expect(render_inline(described_class.new(party: party, role: :gm)).at_css("a.ds-card.party-card")["href"]).to eq("/parties/7/partie-mj")
    expect(render_inline(described_class.new(party: party, role: "player")).at_css("a.ds-card.party-card")["href"]).to eq("/parties/7/partie")
  end

  { "generating" => "accent", "ready" => "success", "failed" => "danger" }.each do |status, tone|
    it "writes the #{status} status in words in a #{tone} status badge" do
      badge = render_inline(described_class.new(party: party(status: status), role: :gm)).at_css(".ds-status-badge")

      expect(badge["class"]).to include("ds-status-badge--#{tone}")
      expect(badge.text.squish).to eq(I18n.t("activerecord.attributes.party.statuses.#{status}"))
    end
  end

  it "explains a failed generation in the reserved slot, and leaves the slot empty otherwise" do
    failed = render_inline(described_class.new(party: party(status: "failed"), role: :gm))
    ready = render_inline(described_class.new(party: party, role: :gm))

    expect(failed.at_css(".party-card__slot").text.squish).to eq(I18n.t("dashboard.card.failed_note"))
    expect(ready.at_css(".party-card__slot")).not_to be_nil
    expect(ready.at_css(".party-card__slot").text.squish).to be_empty
  end

  it "shows the meta line given by the server, and none when there is none" do
    with_meta = render_inline(described_class.new(party: party, role: :player, meta: "MJ Ambre, #AME-5678"))

    expect(with_meta.at_css(".party-card__meta").text).to eq("MJ Ambre, #AME-5678")
    expect(render_inline(described_class.new(party: party, role: :player)).at_css(".party-card__meta")).to be_nil
  end

  it "hides the decorative initial and the chevron from assistive technologies" do
    node = render_inline(described_class.new(party: party(name: "éclats"), role: :gm))

    expect(node.at_css(".party-card__sigil[aria-hidden='true']").text).to eq("É")
    expect(node.at_css("svg.ds-icon")["aria-hidden"]).to eq("true")
  end

  it "takes the initial from the last word of the name, past an elided article" do
    initial = ->(name) { render_inline(described_class.new(party: party(name: name), role: :gm)).at_css(".party-card__sigil").text }

    expect(initial.call("Le Pacte du Sel")).to eq("S")
    expect(initial.call("Sous les Racines d'Ombrelieu")).to eq("O")
  end
end
