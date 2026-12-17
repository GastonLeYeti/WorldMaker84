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
    expect(visible.any? { |x, y| x + 1 == line && visible.include?([ x + 1, y ]) }).to be(true)
  end

  it "shows a seen footpath from the village to the group, the village itself never lit" do
    village = (0...cells.size).flat_map { |y| cells[y].each_index.select { |x| cells[y][x] == "city" }.map { |x| [ x, y ] } }
    fog = player[:map][:fog]

    expect(village).not_to be_empty
    expect(village.map { |x, y| fog[y][x] }.uniq).to eq(%w[seen])
    expect(fog.flatten.count("seen")).to be > 40
  end

  it "seen from high above: 40 x 30 cells of generated forest ground, a dungeon in proportion" do
    map = ShowcaseSamples.fog_map
    walls_x = dungeon.map(&:first)
    walls_y = dungeon.map(&:last)

    expect([ map[:width], map[:height] ]).to eq([ 40, 30 ])
    expect(cells.flatten.uniq).to include("terrain", "empty", "wall", "city", "building")
    expect(cells.flatten.count("terrain")).to be_between(map[:width] * map[:height] * 0.3, map[:width] * map[:height] * 0.7)
    expect(walls_x.max - walls_x.min + 1).to be_between(map[:width] * 0.25, map[:width] * 0.4)
    expect(walls_y.max - walls_y.min + 1).to be_between(map[:height] * 0.2, map[:height] * 0.4)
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
    north = (0..9).flat_map { |y| player[:map][:fog][y] }
    # A label is as wide as four cells around its pawn: two and a half cells clear of the divider.
    on_line = (gm[:tokens] + player[:tokens]).select { |token| (token[:x] + 0.5 - line).abs < 2.5 }

    expect(north.uniq).to eq(%w[unseen])
    expect(on_line).to be_empty
  end

  it "opens the site comparison on the player's view beside the game master's, with its legend and prompt" do
    page = Rails.root.join("site/index.html").read[/<figure class="v-compare.*?<\/ul>/m]

    expect(page).to include('value="60"', 'width="960" height="720"')
    expect(page.index("carte-joueur-clair")).to be < page.index("carte-mj-clair")
    expect(page).to include("Gardien de cendre", "Faites glisser le curseur pour comparer les deux vues.", "Jamais vue", "Déjà vue", "Visible")
  end
end
