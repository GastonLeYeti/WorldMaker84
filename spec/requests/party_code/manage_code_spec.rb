require "rails_helper"

# Acceptance (ticket "Code de partie partageable"), criterion 1 and the
# security requirements 4 and 6: only the game master of the party generates,
# regenerates, revokes and reads its code; closing the party revokes it. The
# contract is at the top of spec/support/party_code_helpers.rb.
RSpec.describe "Party code: isolation matrix", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyCodeHelpers

  describe "matrix of isolation on generation (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :post }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { "/parties/#{party.id}/code" } }
      let(:unchanged_data) { -> { code_rows } }
    end
  end

  describe "matrix of isolation on revocation" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :delete }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { "/parties/#{party.id}/code" } }
      let(:unchanged_data) { -> { code_rows } }

      before { PartyInvitation.issue_code(party: party, creator: game_master) }
    end
  end
end

RSpec.describe "Party code: management by the game master", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyCodeHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }
  let!(:other_table_gm) { gm_of(other_party) }
  let!(:other_table_player) { player_of(other_party) }
  let!(:stranger) { create(:user) }

  around { |example| with_forgery_protection { example.run } }

  describe "refusals leave the code untouched (forged requests)" do
    let!(:code) { issue_code_for(party, game_master) }

    [ :player, :other_table_player, :other_table_gm, :stranger ].each do |who|
      it "refuses to regenerate and to revoke for #{who}, and the code stays active" do
        sign_in_through_form(public_send(who))
        post_code(party)
        expect(response.status).to be_in([ 403, 404 ])
        delete_code(party)
        expect(response.status).to be_in([ 403, 404 ])

        expect(pending_codes(party).pluck(:code)).to eq([ code ])
      end
    end

    it "refuses the game master's request without a CSRF token and changes nothing" do
      sign_in_through_form(game_master)
      before = code_rows
      post code_path(party), headers: { "ACCEPT" => "application/json" }
      expect(response).not_to be_successful
      delete code_path(party), headers: { "ACCEPT" => "application/json" }
      expect(response).not_to be_successful

      expect(code_rows).to eq(before)
    end

    it "does not let a player or a stranger read the code" do
      [ player, stranger, other_table_player ].each do |account|
        sign_in_through_form(account)
        get code_path(party), headers: { "ACCEPT" => "application/json" }

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(code)
      end
    end
  end

  describe "the game master generates, reads, regenerates and revokes" do
    before { sign_in_through_form(game_master) }

    it "generates a code of 16 alphanumerics and shows it to the game master only" do
      post_code(party)

      expect(response).to have_http_status(:created)
      code = response.parsed_body["code"]
      expect(code).to match(/\A[A-Za-z0-9]{16}\z/)
      expect(pending_codes(party).pluck(:code)).to eq([ code ])

      get code_path(party), headers: { "ACCEPT" => "application/json" }
      expect(response.parsed_body).to eq("code" => code)
    end

    it "answers null when the party has no active code" do
      get code_path(party), headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("code" => nil)
    end

    it "revokes the previous code on regeneration and keeps a single active one" do
      old_code = issue_code_for(party, game_master)

      post_code(party)

      new_code = response.parsed_body["code"]
      expect(new_code).not_to eq(old_code)
      expect(pending_codes(party).pluck(:code)).to eq([ new_code ])
      expect(PartyInvitation.find_by(code: old_code)).to be_revoked
    end

    it "revokes the code on demand: nothing is active afterwards and the code no longer works" do
      code = issue_code_for(party, game_master)

      delete_code(party)

      expect(response).to be_successful
      expect(pending_codes(party)).to be_empty
      get code_path(party), headers: { "ACCEPT" => "application/json" }
      expect(response.parsed_body).to eq("code" => nil)

      sign_in_through_form(stranger)
      post_join(code)
      expect(response).to have_http_status(:unprocessable_content)
      expect(membership_of(party, stranger)).to be_nil
    end

    it "does not touch the code of another party" do
      other_code = issue_code_for(other_party, other_table_gm)

      post_code(party)
      delete_code(party)

      expect(pending_codes(other_party).pluck(:code)).to eq([ other_code ])
    end

    it "refuses to generate a code on a closed party (read-only) and creates nothing" do
      close_directly(party)
      before = code_rows

      post_code(party)

      expect(response.status).to be_in([ 403, 404, 422 ])
      expect(code_rows).to eq(before)
    end
  end

  describe "closing the party revokes its active code" do
    it "revokes the code when the party is closed, and the code is then refused" do
      code = issue_code_for(party, game_master)

      expect(party.close).to be(true)

      expect(pending_codes(party)).to be_empty
      expect(PartyInvitation.find_by(code: code)).to be_revoked
    end

    it "revokes the code when the game master closes the party through the closing route" do
      issue_code_for(party, game_master)
      sign_in_through_form(game_master)

      post "/parties/#{party.id}/close", params: { name_confirmation: party.name },
                                         headers: { "ACCEPT" => "application/json", "X-CSRF-Token" => page_csrf_token }

      expect(Party.find(party.id)).to be_closed
      expect(pending_codes(party)).to be_empty
    end
  end
end
