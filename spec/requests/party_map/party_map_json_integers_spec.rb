require "rails_helper"

# JSON numbers are accepted like digit strings by the map settings; floats and
# unexpected types give a 422 with field_errors, never a 500.
RSpec.describe "Map of a party: JSON integer parameters", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }
  let(:valid) { { width: 20, height: 15, ambiance: "forest", cities: 2, density: 30, seed: 4242 }.stringify_keys }

  before { sign_in_via_form(email: game_master.email) }

  def post_json(path, body)
    post "/parties/#{party.id}/#{path}", params: body.to_json,
         headers: { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json" }
  end

  it "accepts JSON integers, seed included, for the preview and the save" do
    post_json("map_preview", valid)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["seed"]).to eq(4242)

    post_json("map", valid.merge("mode" => "generated"))
    expect(response).to have_http_status(:created)
  end

  it "accepts JSON integers for an empty grid" do
    post_json("map", { "mode" => "empty", "width" => 5, "height" => 4 })
    expect(response).to have_http_status(:created)
  end

  {
    "float" => 2.5, "whole float" => 20.0, "boolean" => true, "array" => [ 1 ],
    "object" => { "a" => 1 }, "malformed string" => "12abc", "null" => nil
  }.each do |label, value|
    it "answers 422 with field_errors for a #{label} in every numeric field" do
      %w[width height cities density seed].each do |key|
        post_json("map_preview", valid.merge(key => value))
        next if value.nil? && key == "seed" # missing seed is drawn by the server

        expect(response).to have_http_status(:unprocessable_content), "#{key}: #{response.status}"
        expect(response.parsed_body["field_errors"].keys).to eq([ key ])
      end
    end
  end

  it "answers 422 for a huge integer seed and for a numeric ambiance" do
    post_json("map_preview", valid.merge("seed" => 10**40))
    expect(response.parsed_body["field_errors"].keys).to eq([ "seed" ])
    post_json("map", valid.merge("mode" => "generated", "ambiance" => 7))
    expect(response.parsed_body["field_errors"].keys).to eq([ "ambiance" ])
  end
end
