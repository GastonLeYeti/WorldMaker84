require "rails_helper"

# The time of an answer to a player must not depend on a cell he does not know:
# the fields of view are worked out as often whether it holds a wall or not.
RSpec.describe "Cost of the tactical combat answers", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:hidden) { [ 9, 4 ] }
  let(:bomb) { create(:armory, universe: party.universe, range: 8, range_type: "area", area_shape: "circle", area_size: 1) }

  before do
    fix_initiative_die
    draw_scene(scene, *[ "......#....." ] * 6, ".A....#.....")
    far_sighted(scene[:alia])
    go_online(party, scene[:alia_user])
    start_until_alia(scene, characters: [ scene[:alia] ])
    sign_in_through_form(scene[:alia_user])
  end

  # Number of sight computations (one field of view or a union) while running
  # the block.
  def sight_computations
    count = 0
    %i[visible_cells visible_union].each do |name|
      allow(Fog::SymmetricShadowcasting).to receive(name).and_wrap_original do |original, **options|
        count += 1
        original.call(**options)
      end
    end
    yield
    count
  end

  # The cost of the same request with the unseen cell empty, then walled.
  def costs_on_hidden_cell
    %w[empty wall].map do |kind|
      rewrite_cell(scene[:map], hidden, kind)
      sight_computations { yield }
    end
  end

  it "reads an area laid on an unseen cell at the same cost" do
    empty, walled = costs_on_hidden_cell { read_json(area_path(party, bomb, x: hidden[0], y: hidden[1])) }

    expect(walled).to eq(empty)
  end

  it "shows an aim laid on an unseen cell at the same cost" do
    empty, walled = costs_on_hidden_cell { accepted_aim(party, bomb, x: hidden[0], y: hidden[1]) }

    expect(walled).to eq(empty)
  end

  it "asks whether a cell is known before what it holds, for a path as for an effect" do
    viewpoint = -> { CombatViewpoint.new(scene[:map].reload, pawn: scene[:alia].token_position) }

    %i[path_grid effect_grid].each do |grid|
      empty, walled = costs_on_hidden_cell { viewpoint.call.public_send(grid).opaque?(*hidden) }

      expect(walled).to eq(empty)
    end
  end
end
