require "rails_helper"

# Complement to map_editor_spec.rb (review point): the size of a `changes` batch
# is capped at the cell count of the largest grid.
RSpec.describe "Size limit of a map edit batch", :map_editor, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready) }
  let!(:game_master) { gm_of_party(party) }
  let!(:map) do
    create(:map_state, party: party, width: 20, height: 20,
                       cells: editor_grid(20, 20, {}), start_points: [ [ 2, 2 ] ])
  end

  around { |example| with_forgery_protection { example.run } }

  def batch(size) = { changes: Array.new(size) { { x: 1, y: 1, kind: "wall" } } }

  it "refuses a batch above MapState::MAX_SIZE squared in 422 and writes nothing" do
    sign_in_through_form(game_master)
    before = stored_map(map)
    patch_map(party, batch(MapState::MAX_SIZE**2 + 1))

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body["errors"].join).to include("trop volumineux")
    expect(stored_map(map)).to eq(before)
  end

  it "accepts a batch of exactly MapState::MAX_SIZE squared changes" do
    sign_in_through_form(game_master)
    patch_map(party, batch(MapState::MAX_SIZE**2))

    expect(response).to have_http_status(:ok)
  end
end
