require "rails_helper"

# Wide limit, per account, on the reads of the tactical combat.
RSpec.describe "Limits of the tactical combat reads", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:bomb) { create(:armory, universe: party.universe, range: 5, range_type: "area", area_shape: "circle", area_size: 1) }

  before do
    fix_initiative_die
    start_until_alia(scene)
    sign_in_through_form(scene[:alia_user])
  end

  { "reachable cells" => [ 120, ->(spec) { spec.reachable_cells_path(spec.party) } ],
    "targeting" => [ 120, ->(spec) { spec.targeting_path(spec.party, spec.bomb) } ],
    "area" => [ 600, ->(spec) { spec.area_path(spec.party, spec.bomb, x: 2, y: 2) } ] }.each do |label, (limit, path)|
    it "serves #{limit} reads of the #{label} a minute, then answers 429 with a French message" do
      url = path.call(self)
      allow(ActionController::Base.cache_store).to receive(:increment).and_return(limit, limit + 1)
      read_json(url)
      send_json(:get, url)

      expect(response).to have_http_status(:too_many_requests)
      expect(response.parsed_body["errors"]).to eq([ I18n.t("combats.errors.too_many_reads") ])
    end
  end
end
