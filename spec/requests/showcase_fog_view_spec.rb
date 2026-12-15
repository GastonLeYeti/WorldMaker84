require "rails_helper"

# The fog comparison of the public site: the game master sees the whole map with the
# creature hidden in the dungeon, a player sees three states and only the pawns in sight.
RSpec.describe "Showcase fog comparison" do
  let(:gm) { ShowcaseSamples.fog_view("gm") }
  let(:player) { ShowcaseSamples.fog_view("player") }
  let(:states) { player[:map][:fog].flatten }
  let(:dungeon) { (10..14).flat_map { |x| (1..4).map { |y| [ x, y ] } } }

  it "shows the game master the entire map, without fog, and the Ashen Warden" do
    expect(gm[:map]).not_to have_key(:fog)
    expect(gm[:map][:cells].flatten).not_to include(nil)
    expect(gm[:tokens].map { |token| token[:label] }).to include("Gardien de cendre")
  end

  it "gives the player the three states, with the dungeon never seen" do
    expect(states.uniq).to match_array(%w[visible seen unseen])
    expect(dungeon.map { |x, y| player[:map][:fog][y][x] }.uniq).to eq(%w[unseen])
  end

  it "sends the player no kind for a never seen cell and no pawn outside the visible cells" do
    fog = player[:map][:fog]
    unseen_kinds = fog.each_with_index.flat_map { |row, y| row.each_index.select { |x| row[x] == "unseen" }.map { |x| player[:map][:cells][y][x] } }

    expect(unseen_kinds.uniq).to eq([ nil ])
    expect(player[:tokens].map { |token| token[:label] }).not_to include("Gardien de cendre", "Oren")
    expect(player[:tokens].all? { |token| fog[token[:y]][token[:x]] == "visible" }).to be(true)
  end

  it "lights only the base vision radius around the connected pawns" do
    visible = player[:map][:fog].each_with_index.flat_map { |row, y| row.each_index.select { |x| row[x] == "visible" }.map { |x| [ x, y ] } }
    reach = ShowcaseSamples::FOG_CONNECTED.product(visible).map { |(cx, cy), (x, y)| Math.hypot(x - cx, y - cy) }

    expect(visible.all? { |x, y| ShowcaseSamples::FOG_CONNECTED.any? { |cx, cy| Math.hypot(x - cx, y - cy) <= ShowcaseSamples::FOG_RADIUS } }).to be(true)
    expect(ShowcaseSamples::FOG_RADIUS).to eq(4)
    expect(reach).not_to be_empty
  end

  it "opens the site comparison on the player's view beside the game master's, the creature in sight" do
    page = Rails.root.join("site/index.html").read[/<figure class="v-compare.*?<\/figure>/m]

    expect(page).to include('value="58"')
    expect(page.index("carte-joueur-clair")).to be < page.index("carte-mj-clair")
    expect(page).to include("Gardien de cendre")
  end
end
