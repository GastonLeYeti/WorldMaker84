require "rails_helper"

# The move of a pawn must not tell a player anything about cells he cannot
# see, and a hidden pawn that moves must leave no broadcast on the table.
RSpec.describe "Fog of war: moving a pawn towards a hidden cell", :fog_of_war, :token_move, type: :request do
  include AccountsHelpers

  let!(:scene) { fog_scene }
  let(:party) { scene[:party] }
  let(:users) { scene[:users] }
  let(:pawns) { scene[:pawns] }

  around { |example| with_forgery_protection { example.run } }

  before { go_online(party, users[:a]) }

  def answer = [ response.status, response.body ]

  it "gives the same answer for a hidden free cell, a hidden wall and a hidden occupied cell" do
    sign_in_through_form(users[:a])
    answers = [ [ 12, 3 ], [ 8, 3 ], [ 14, 3 ] ].map do |x, y|
      patch_move(party, pawns[:a].id, x: x, y: y)
      answer
    end

    expect(answers.uniq.size).to eq(1)
    expect(answers.first.first).to eq(422)
    expect(TokenPosition.find(pawns[:a].id).slice(:x, :y).values).to eq([ 2, 3 ])
    expect(all_broadcasts).to be_empty
  end

  it "keeps the specific answer for a visible wall" do
    sign_in_through_form(users[:a])
    patch_move(party, pawns[:a].id, x: 4, y: 3)

    expect(response.parsed_body["errors"].first).to include("mur")
  end

  it "leaves the game master unrestricted" do
    sign_in_through_form(scene[:gm])
    patch_move(party, pawns[:d].id, x: 8, y: 3)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body["errors"].first).to include("mur")
  end

  it "broadcasts nothing to the table nor to the TV when a hidden pawn moves between hidden cells" do
    usable_tv_link(party)
    sign_in_through_form(scene[:gm])
    patch_move(party, pawns[:d].id, x: 16, y: 3)

    expect(response).to have_http_status(:ok)
    expect(stream_messages(table_stream_of(party))).to be_empty
    expect(stream_messages(screen_stream_of(party))).to be_empty
    expect(stream_messages(gm_stream_of(party)).map { |m| m["event"] }).to eq([ "token_moved" ])
  end
end
