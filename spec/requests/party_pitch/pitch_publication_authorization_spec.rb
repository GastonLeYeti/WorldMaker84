require "rails_helper"

# Acceptance (ticket "Publication du Pitch par le MJ"), criteria 2 and 3: the
# publication is reserved to the game master of the party, forged requests and
# requests without a valid CSRF token are refused and leave the pitch
# unpublished. Contract at the top of spec/support/pitch_publication_helpers.rb.
RSpec.describe "Publishing the pitch of a party: who may publish", type: :request do
  include AccountsHelpers
  include ActiveJob::TestHelper
  include PartyMembershipHelpers
  include PartyGenerationJobHelpers
  include PartyPitchHelpers
  include PitchPublicationHelpers

  let(:party) { ready_party(pitch: "Une brume sur la lande") }
  let(:other_party) { ready_party(pitch: "Une autre table") }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }
  let!(:other_table_player) { player_of(other_party) }
  let!(:other_table_gm) { gm_of(other_party) }
  let!(:stranger) { create(:user) }

  around { |example| with_forgery_protection { example.run } }

  def expect_still_unpublished
    expect(published?(party)).to be(false)
    expect(fresh(party).published_pitch).to be_nil
  end

  describe "criterion 2: given a player of the table, a player of another table and an anonymous visitor, " \
           "when each sends a forged publication request, the answer is the one of an unknown party (404) " \
           "for the player and the stranger, a redirect to sign-in for the visitor, and the pitch stays " \
           "unpublished in the database" do
    it "answers 404 to a player of the table and keeps the pitch unpublished" do
      sign_in_through_form(player)
      post_pitch_publish(party)

      expect(response).to have_http_status(:not_found)
      expect_still_unpublished
    end

    it "answers the player exactly like an unknown party (same status as a non-existent id)" do
      sign_in_through_form(player)
      post_pitch_publish(Party.new(id: Party.maximum(:id) + 1_000))
      unknown_status = response.status
      post_pitch_publish(party)

      expect(response.status).to eq(unknown_status)
      expect_still_unpublished
    end

    it "answers 404 to a player of another table and keeps the pitch unpublished" do
      sign_in_through_form(other_table_player)
      post_pitch_publish(party)

      expect(response).to have_http_status(:not_found)
      expect_still_unpublished
    end

    it "answers 404 to the game master of another table and keeps the pitch unpublished" do
      sign_in_through_form(other_table_gm)
      post_pitch_publish(party)

      expect(response).to have_http_status(:not_found)
      expect_still_unpublished
    end

    it "answers 404 to a stranger who belongs to no party and keeps the pitch unpublished" do
      sign_in_through_form(stranger)
      post_pitch_publish(party)

      expect(response).to have_http_status(:not_found)
      expect_still_unpublished
    end

    it "redirects an anonymous visitor to the sign-in page and keeps the pitch unpublished" do
      token = csrf_token_from("/users/sign_in")
      post_pitch_publish(party, token: token, json: false)

      expect(response).to redirect_to("/users/sign_in")
      expect_still_unpublished
    end

    it "never publishes the pitch of another party the game master only plays in" do
      create(:party_membership, :player, party: other_party, user: game_master)
      sign_in_through_form(game_master)
      post_pitch_publish(other_party)

      expect(response).to have_http_status(:not_found)
      expect(published?(other_party)).to be(false)
    end

    it "lets the game master of the party publish (2xx)" do
      sign_in_through_form(game_master)
      post_pitch_publish(party)

      expect(response).to have_http_status(:success)
      expect(published?(party)).to be(true)
    end
  end

  describe "criterion 3: given a publication request of the game master without a valid CSRF token, " \
           "when it is sent, it is refused and the pitch stays unpublished" do
    before { sign_in_through_form(game_master) }

    it "refuses the request without any CSRF token and keeps the pitch unpublished" do
      post_pitch_publish(party, token: :none)

      expect(response).not_to have_http_status(:success)
      expect_still_unpublished
    end

    it "refuses the request with a forged CSRF token and keeps the pitch unpublished" do
      post_pitch_publish(party, token: "forged-token")

      expect(response).not_to have_http_status(:success)
      expect_still_unpublished
    end

    it "refuses an HTML form post without authenticity token and keeps the pitch unpublished" do
      post_pitch_publish(party, token: :none, json: false)

      expect(response).not_to have_http_status(:success)
      expect_still_unpublished
    end
  end
end

RSpec.describe "Publishing the pitch of a party: isolation matrix (criterion 2)", type: :request do
  it_behaves_like "une ressource cloisonnée à la partie" do
    let(:request_verb) { :post }
    let(:request_format) { :json }
    let(:allowed_roles) { :gm_only }
    let(:path_for_party) { ->(target) { "/parties/#{target.id}/pitch/publish" } }
    let(:unchanged_data) { -> { Party.find(party.id).pitch_published? } }
  end
end
