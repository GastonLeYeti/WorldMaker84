require "rails_helper"

# Acceptance (Trello MSMF2kjj, criteria 3 and 4, through the real creation
# route): the sheet created by a player of the table gets its pawn on the start
# point of the map, then on the nearest free cell. A refused creation places
# nothing. Contract: spec/factories/token_positions.rb and
# spec/requests/character_creation/character_creation_spec.rb.
RSpec.describe "Pawn placed by the creation of a sheet", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include MapStateHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let!(:race) { create(:race, universe: party.universe) }
  let!(:job) { create(:job, universe: party.universe) }
  let!(:bonus) { create(:skill, name: "Climbing") }
  let(:start) { [ 2, 1 ] }
  # Every neighbour of the start (diagonals included) is a wall but [3, 1].
  let(:walls) { [ [ 1, 0 ], [ 2, 0 ], [ 3, 0 ], [ 1, 1 ], [ 1, 2 ], [ 2, 2 ], [ 3, 2 ] ] }
  let!(:map) do
    build_map(party, cells: grid_with(6, 4, walls.index_with { :wall }), start_points: [ start ]).tap(&:save!)
  end
  let(:points) { { strength: 2, dexterity: 2, constitution: 2, intelligence: 0, wisdom: 0, charisma: 0 } }
  let(:valid_params) { { name: "Aldra", race_id: race.id, job_id: job.id, bonus_skill_id: bonus.id, points: points } }

  def player_creates_sheet(params = valid_params)
    account = create_account(SecureRandom.hex(2)).tap { |user| join(party, user, player_role) }
    sign_in_via_form(email: account.email)
    post "/parties/#{party.id}/characters", params: params, as: :json
    Character.find_by(party_id: party.id, user_id: account.id)
  end

  def cell_of(character)
    token = TokenPosition.find_by(character_id: character.id)
    token && [ token.x, token.y ]
  end

  it "criterion 3: puts the pawn of the created sheet on the free start point" do
    character = player_creates_sheet

    expect(response).to have_http_status(:created)
    expect(cell_of(character)).to eq(start)
  end

  it "criterion 4: puts the pawn of a second sheet on the nearest free cell, never a wall nor the taken start" do
    player_creates_sheet
    reset!
    second = player_creates_sheet

    expect(response).to have_http_status(:created)
    expect(cell_of(second)).to eq([ 3, 1 ])
  end

  it "places no pawn when the creation is refused (6 points rule broken)" do
    expect { player_creates_sheet(valid_params.merge(points: points.merge(charisma: 3))) }
      .not_to change(TokenPosition, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end
end
