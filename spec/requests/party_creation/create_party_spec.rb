require "rails_helper"

# Acceptance (ticket "Création d'une partie : nom, univers de départ, taille,
# X éléments pour chaque section et Pitch, statut « en génération » immédiat").
# The contract is described at the top of spec/support/party_creation_helpers.rb.
RSpec.describe "Creation of a party", type: :request do
  include AccountsHelpers
  include PartyGenerationJobHelpers
  include PartyCreationHelpers

  around do |example|
    with_test_queue_adapter { with_forgery_protection { example.run } }
  end

  let(:game_master) { create(:user) }
  let!(:official) { official_universe_with_content }

  def created_party = Party.order(:id).last

  describe "criterion 1: a visitor cannot create a party" do
    it "redirects an anonymous visitor to the sign-in page; no party, no membership, no job is created" do
      get "/users/sign_in"
      visitor_token = response.body[/name="csrf-token" content="([^"]+)"/, 1]
      before = creation_row_counts

      post creation_path, params: { party: creation_params(universe_id: official.id) },
                        headers: { "X-CSRF-Token" => visitor_token }

      expect(response).to redirect_to("/users/sign_in")
      expect(creation_row_counts).to eq(before)
      expect(enqueued_generation_jobs).to be_empty
    end

    it "creates nothing for a signed-in account whose request carries no valid CSRF token" do
      sign_in_through_form(game_master)
      before = creation_row_counts

      post creation_path, params: { party: creation_params(universe_id: official.id) },
                        headers: { "X-CSRF-Token" => "forged-token" }

      expect(response).not_to have_http_status(:redirect)
      expect(creation_row_counts).to eq(before)
      expect(enqueued_generation_jobs).to be_empty

      create_party(creation_params(universe_id: official.id))
      expect(response).to have_http_status(:redirect), "control: the same request with a valid token creates the party"
    end

    it "is never routed as a GET: a GET with the parameters creates nothing" do
      sign_in_through_form(game_master)
      before = creation_row_counts

      get creation_path, params: { party: creation_params(universe_id: official.id) }

      expect(creation_row_counts).to eq(before)
      expect(enqueued_generation_jobs).to be_empty
    end
  end

  describe "criterion 2: a universe outside the reach of the game master gives a 404 (IDOR)" do
    let(:other_gm) { create(:user) }
    let!(:foreign_universe) { create(:universe, owner: other_gm, name: "Royaume secret de l'autre MJ") }

    # Control: the route exists and accepts the game master's official choice,
    # so that the 404 below comes from the scope, not from a missing route.
    # The control legitimately enqueues its own generation job: the queue is
    # emptied so that each example only observes the refused request.
    before do
      sign_in_through_form(game_master)
      create_party(creation_params(universe_id: official.id))
      expect(response).to have_http_status(:redirect)
      ActiveJob::Base.queue_adapter.enqueued_jobs.clear
    end

    it "answers 404 to the forged id of another game master's own universe, reveals nothing and creates nothing" do
      before = creation_row_counts

      create_party(creation_params(universe_id: foreign_universe.id))

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(foreign_universe.name)
      expect(response.body).not_to include(other_gm.email)
      expect(creation_row_counts).to eq(before)
      expect(enqueued_generation_jobs).to be_empty
    end

    it "answers the very same 404 to an unknown universe id, without any write" do
      create_party(creation_params(universe_id: foreign_universe.id))
      foreign = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]
      before = creation_row_counts

      create_party(creation_params(universe_id: Universe.maximum(:id).to_i + 1000))

      expect(response).to have_http_status(:not_found)
      expect([ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]).to eq(foreign)
      expect(creation_row_counts).to eq(before)
      expect(enqueued_generation_jobs).to be_empty
    end

    it "never reuses a universe already attached to a party, even one owned by the game master" do
      used = create(:universe, owner: game_master, name: "Univers déjà joué")
      create(:party, :ready, universe: used)
      before = creation_row_counts

      create_party(creation_params(universe_id: used.id))

      expect([ 404, 422 ]).to include(response.status)
      expect(creation_row_counts).to eq(before)
      expect(enqueued_generation_jobs).to be_empty
    end
  end

  describe "criterion 3: the status is written by the server only" do
    before { sign_in_through_form(game_master) }

    %w[ready failed].each do |forged|
      it "ignores a forged status « #{forged} »: the party is « en génération »" do
        create_party(creation_params(universe_id: official.id, status: forged))

        expect(response).to have_http_status(:redirect)
        expect(created_party.status).to eq(generating_key)
      end
    end
  end

  describe "criterion 4: invalid entries are refused and nothing is written nor enqueued" do
    before { sign_in_through_form(game_master) }

    {
      "an empty name" => { name: "" },
      "a size other than small / medium / large" => { size: "huge" },
      "a negative X weapons" => { weapons_count: "-1" },
      "a non numeric X creatures (other than « all »)" => { creatures_count: "beaucoup" },
      "a decimal X weapons" => { weapons_count: "2.5" }
    }.each do |label, invalid|
      it "refuses #{label} with a validation error (422), without any write nor job" do
        before = creation_row_counts

        create_party(creation_params(universe_id: official.id, **invalid))

        expect(response).to have_http_status(:unprocessable_content)
        expect(creation_row_counts).to eq(before)
        expect(enqueued_generation_jobs).to be_empty
      end
    end
  end

  describe "criterion 5: official universe, medium size, empty pitch" do
    before { sign_in_through_form(game_master) }

    it "answers without running the generation; the party is « en génération » with its creator as sole member, game master" do
      allow(PartyGeneration).to receive(:launch).and_call_original
      allow(PartyGeneration).to receive(:generate)

      create_party(creation_params(universe_id: official.id, size: "medium", pitch: ""))

      expect(response).to have_http_status(:redirect)
      party = created_party
      expect(party.status).to eq(generating_key)
      expect(party.name).to eq("Les Brumes d'Ys")
      expect(party.pitch.to_s).to eq("")
      expect(party.party_memberships.pluck(:user_id, :role)).to eq([ [ game_master.id, gm_role_key ] ])
      expect(PartyGeneration).to have_received(:launch).once
      expect(PartyGeneration).not_to have_received(:generate)
    end

    it "enqueues exactly one generation job, for this party" do
      create_party(creation_params(universe_id: official.id))

      expect(enqueued_generation_jobs.size).to eq(1)
      expect(enqueued_generation_jobs.first[:args]).to eq([ created_party.id ])
    end

    it "attaches the party to a copy owned by the game master, never to the official universe" do
      create_party(creation_params(universe_id: official.id))

      copy = created_party.universe
      expect(copy.id).not_to eq(official.id)
      expect(copy.official).to be(false)
      expect(copy.owner_id).to eq(game_master.id)
      expect(copy.races.pluck(:name)).to match_array(%w[Elfe Nain])
      expect(copy.jobs.pluck(:name)).to eq([ "Rôdeur" ])
    end

    it "copies the referential: changing the copy leaves the official universe unchanged" do
      create_party(creation_params(universe_id: official.id))

      created_party.universe.races.find_by!(name: "Elfe").update!(name: "Elfe des brumes")

      expect(official.races.reload.pluck(:name)).to match_array(%w[Elfe Nain])
    end

    it "makes the copy before the generation is enqueued" do
      attached_at_launch = nil
      allow(PartyGeneration).to receive(:launch) do |party|
        attached_at_launch = Party.find(party.id).universe
      end

      create_party(creation_params(universe_id: official.id))

      expect(attached_at_launch).not_to be_nil
      expect(attached_at_launch.official).to be(false)
      expect(attached_at_launch.races.count).to eq(2)
    end
  end

  describe "criterion 6: blank universe" do
    before { sign_in_through_form(game_master) }

    it "attaches the party to a new blank universe of the game master, with no content copied" do
      before_universes = Universe.pluck(:id)

      create_party(creation_params(universe_id: PartiesController::BLANK))

      expect(response).to have_http_status(:redirect)
      universe = created_party.universe
      expect(before_universes).not_to include(universe.id)
      expect(universe.official).to be(false)
      expect(universe.owner_id).to eq(game_master.id)
      expect([ universe.races.count, universe.jobs.count, universe.armories.count ]).to eq([ 0, 0, 0 ])
      expect(enqueued_generation_jobs.size).to eq(1)
    end
  end

  describe "criterion 7: X per section and size" do
    before { sign_in_through_form(game_master) }

    it "stores X weapons = 50 and X creatures = 50 when no X is sent" do
      create_party(creation_params(universe_id: official.id))

      expect([ created_party.weapons_draw, created_party.creatures_draw ]).to eq([ 50, 50 ])
    end

    it "stores X weapons = 0 and X creatures = « all » independently" do
      create_party(creation_params(universe_id: official.id, weapons_count: "0", creatures_count: "all"))

      expect([ created_party.weapons_draw, created_party.creatures_draw ]).to eq([ 0, :all ])
    end

    it "stores X weapons = « all » and X creatures = 12 independently" do
      create_party(creation_params(universe_id: official.id, weapons_count: "all", creatures_count: "12"))

      expect([ created_party.weapons_draw, created_party.creatures_draw ]).to eq([ :all, 12 ])
    end

    { "small" => 10, "medium" => 30, "large" => 50 }.each do |size, npcs|
      it "reads the size « #{size} » back as #{npcs} NPCs" do
        create_party(creation_params(universe_id: official.id, size: size))

        expect(created_party.size).to eq(size)
        expect(created_party.npc_count).to eq(npcs)
      end
    end
  end
end
