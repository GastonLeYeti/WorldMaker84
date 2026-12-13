require "rails_helper"

RSpec.describe PresenceStackComponent, type: :component do
  let(:player) { described_class::Player }
  let(:players) { [ player.new(name: "Maëlle", online: true), player.new(name: "Selka", online: false) ] }

  it "draws one pawn per player with its initial, full when online and dashed when offline" do
    node = render_inline(described_class.new(players: players, role: :gm))
    pawns = node.css("li svg.ds-pawn")

    expect(pawns.size).to eq(2)
    expect(pawns.map { |pawn| pawn.at_css("text").text }).to eq(%w[M S])
    expect(pawns.first["class"]).not_to include("ds-pawn--offline")
    expect(pawns.last["class"]).to include("ds-pawn--offline")
  end

  it "writes the state of every player for assistive technology, the colour is never alone" do
    node = render_inline(described_class.new(players: players, role: :player))

    expect(node.css("li .ds-visually-hidden").map(&:text)).to eq([ "Maëlle, connecté", "Selka, hors ligne" ])
    expect(node.css("svg.ds-pawn").map { |pawn| pawn["aria-hidden"] }.uniq).to eq([ "true" ])
  end

  it "shows « TV connectée » to the game master when the screen is connected" do
    expect(render_inline(described_class.new(players: players, role: :gm, tv_connected: true)).text).to include("TV connectée")
  end

  it "never shows « TV connectée » to a player nor when no screen is connected" do
    expect(render_inline(described_class.new(players: players, role: :player, tv_connected: true)).text).not_to include("TV connectée")
    expect(render_inline(described_class.new(players: players, role: :gm, tv_connected: false)).text).not_to include("TV connectée")
  end

  it "carries no control" do
    expect(render_inline(described_class.new(players: players, role: :gm, tv_connected: true)).css("button, a, input")).to be_empty
  end
end
