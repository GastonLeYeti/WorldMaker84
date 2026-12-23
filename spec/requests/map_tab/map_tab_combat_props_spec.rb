require "rails_helper"
require "json"

# Carte tab during play: the page hands the island the texts of the combat
# screens and, to the game master only, the sheets of the party (to match
# their pawns when starting a combat) and the bestiary of its universe (to
# place a creature), as explicit allow-lists. The game master projection of
# the combat names the fighter of each participant (damage and healing
# requests). A player gets neither the sheets nor the bestiary.
RSpec.describe "Carte tab, combat data of the island", :combat, type: :request do
  include AccountsHelpers

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  def island_props
    JSON.parse(Nokogiri::HTML(response.body).at_css('[data-island="map"]')["data-island-props"])
  end

  def visit_map_tab(account)
    sign_in_through_form(account)
    get TabRegistry.find(:map, party.role_of(account).to_sym).path_for(party)
    expect(response).to have_http_status(:ok)
  end

  it "gives the game master the sheets with their pawn and the bestiary of the universe only" do
    create(:creature, universe: create(:universe), name: "Créature d'ailleurs")
    visit_map_tab(scene[:gm])

    characters = island_props["characters"]
    expect(characters.map(&:keys).uniq).to eq([ %w[id name token_id] ])
    expect(characters.map { |entry| entry["name"] }).to contain_exactly("Alia", "Brom")
    expect(characters.find { |entry| entry["name"] == "Alia" }["token_id"]).to eq(scene[:alia].token_position.id)

    creatures = island_props["creatures"]
    expect(creatures.map(&:keys).uniq).to eq([ %w[id name hit_points] ])
    expect(creatures.map { |entry| entry["name"] }).to contain_exactly("Goule", "Loup des brumes")
    expect(island_props["labels"].keys).to include("combat", "creatures")
    expect(island_props["labels"]["combat"].keys).to include("initiative_order", "movement")
  end

  it "gives a player the combat texts but neither the sheets, nor the bestiary, nor the creature texts" do
    visit_map_tab(scene[:alia_user])

    expect(island_props.keys).not_to include("characters", "creatures", "mapPublished")
    expect(island_props["labels"].keys).to include("combat")
    expect(island_props["labels"].keys).not_to include("creatures")
    expect(response.body).not_to include("Goule")
  end

  it "names the fighter of each participant in the game master projection only" do
    sign_in_through_form(scene[:gm])
    fix_initiative_die
    start_combat(party, characters: [ scene[:alia] ], creature_tokens: [ scene[:wolf_token] ])

    gm = read_combat(party)["participants"]
    expect(gm.map { |entry| [ entry["character_id"], entry["creature_token_id"] ] })
      .to contain_exactly([ scene[:alia].id, nil ], [ nil, scene[:wolf_token].id ])

    sign_in_through_form(scene[:alia_user])
    table = read_combat(party)["participants"]
    expect(table.flat_map(&:keys).uniq).to contain_exactly("id", "name", "kind", "current")
  end
end
