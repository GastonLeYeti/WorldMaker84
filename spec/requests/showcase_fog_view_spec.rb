require "rails_helper"

# The fog comparison of the public site: the game master sees the whole map with the
# creature hidden in the dungeon, a player sees three states and only the pawns in sight.
RSpec.describe "Showcase fog comparison" do
  let(:gm) { ShowcaseSamples.fog_view("gm") }
  let(:player) { ShowcaseSamples.fog_view("player") }
  let(:states) { player[:map][:fog].flatten }
  let(:cells) { ShowcaseSamples.fog_map[:cells] }
  let(:line) { ShowcaseSamples.fog_map[:width] * ShowcaseSamples::FOG_SPLIT }
  let(:dungeon) { (0...cells.size).flat_map { |y| cells[y].each_index.select { |x| cells[y][x] == "wall" }.map { |x| [ x, y ] } } }
  let(:visible) { player[:map][:fog].each_with_index.flat_map { |row, y| row.each_index.select { |x| row[x] == "visible" }.map { |x| [ x, y ] } } }

  it "shows the game master the entire map, without fog, and the Ashen Warden" do
    expect(gm[:map]).not_to have_key(:fog)
    expect(gm[:map][:cells].flatten).not_to include(nil)
    expect(gm[:tokens].map { |token| token[:label] }).to include("Gardien de cendre")
  end

  it "gives the player the three states, with the dungeon on the player's side of the divider never seen" do
    left = dungeon.select { |x, _| x + 1 <= line }

    expect(states.uniq).to match_array(%w[visible seen unseen])
    expect(left).not_to be_empty
    expect(left.map { |x, y| player[:map][:fog][y][x] }.uniq).to eq(%w[unseen])
  end

  it "cuts the dungeon in two with the divider, the game master's half in full view with the Ashen Warden" do
    gm_side = dungeon.select { |x, _| x >= line }
    warden = gm[:tokens].find { |token| token[:label] == "Gardien de cendre" }

    expect(dungeon.any? { |x, _| x + 1 <= line }).to be(true)
    expect(gm_side).not_to be_empty
    expect(warden[:x]).to be >= line
    expect(gm[:map][:cells].flatten).not_to include(nil)
  end

  it "carries the visible ground around the group across the divider, so both views read as one map" do
    expect(visible.any? { |x, _| x + 1 <= line }).to be(true)
    expect(visible.any? { |x, _| x >= line }).to be(true)
    expect(visible.any? { |x, _| x < line && x + 1 > line }).to be(true)
  end

  it "sends the player no kind for a never seen cell and no pawn outside the visible cells" do
    fog = player[:map][:fog]
    unseen_kinds = fog.each_with_index.flat_map { |row, y| row.each_index.select { |x| row[x] == "unseen" }.map { |x| player[:map][:cells][y][x] } }

    expect(unseen_kinds.uniq).to eq([ nil ])
    expect(player[:tokens].map { |token| token[:label] }).not_to include("Gardien de cendre")
    expect(player[:tokens].all? { |token| fog[token[:y]][token[:x]] == "visible" }).to be(true)
  end

  it "lights only the base vision radius around the connected pawns" do
    expect(ShowcaseSamples::FOG_RADIUS).to eq(4)
    expect(visible).not_to be_empty
    expect(visible.all? { |x, y| ShowcaseSamples::FOG_CONNECTED.any? { |cx, cy| Math.hypot(x - cx, y - cy) <= ShowcaseSamples::FOG_RADIUS } }).to be(true)
  end

  it "leaves the north of the player's view never seen, with no pawn or label on the divider" do
    north = (0..1).flat_map { |y| player[:map][:fog][y] }
    on_line = (gm[:tokens] + player[:tokens]).select { |token| (token[:x]...(token[:x] + 1)).cover?(line) }

    expect(north.uniq).to eq(%w[unseen])
    expect(on_line).to be_empty
  end

  it "opens the site comparison on the player's view beside the game master's, with its legend and prompt" do
    page = Rails.root.join("site/index.html").read[/<figure class="v-compare.*?<\/ul>/m]

    expect(page).to include('value="60"')
    expect(page.index("carte-joueur-clair")).to be < page.index("carte-mj-clair")
    expect(page).to include("Gardien de cendre", "Faites glisser le curseur pour comparer les deux vues.", "Jamais vue", "Déjà vue", "Visible")
  end
end
