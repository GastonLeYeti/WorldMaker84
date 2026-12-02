require "rails_helper"

# Acceptance, criterion 1: only the game master of the party creates, changes or
# deletes a session of it, even with a forged request. A stranger and a player of
# another table get the 404 of any unknown party, a player is refused the same
# way (a denied and an unknown record are indistinguishable), a visitor is sent
# to the sign-in page; nothing is created, changed or deleted and no e-mail is
# queued. The contract is described in spec/support/game_session_proposal_helpers.rb.
RSpec.describe "Session of a party: who may create, change and delete it", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include GameSessionProposalHelpers

  # The clock is frozen before any `let!` or `before` hook runs, so that every
  # record, token and request date is checked against `now`, never the real date.
  around { |example| travel_to(now) { example.run } }

  let(:query) { proposal[:game_session].to_query("game_session") }

  def session_of(party)
    gm_membership = party.party_memberships.find_by!(role: gm_role)
    GameSession.find_by(party_id: party.id) || new_session(party, gm_membership.user)
  end

  describe "creation (matrix: anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :post }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { "#{collection_path(party)}?#{query}" } }
      let(:unchanged_data) { -> { [ GameSession.count, enqueued_jobs.size ] } }
    end
  end

  describe "modification (same matrix, and a session of another table)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :patch }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { "#{member_path(session_of(party))}?game_session%5Bmessage%5D=Nouveau" } }
      let(:other_party_resource_path) do
        ->(party, other) { "#{collection_path(party)}/#{session_of(other).id}?game_session%5Bmessage%5D=Nouveau" }
      end
      let(:unchanged_data) { -> { snapshot } }
    end
  end

  describe "deletion (same matrix, and a session of another table)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :delete }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { member_path(session_of(party)) } }
      let(:other_party_resource_path) { ->(party, other) { "#{collection_path(party)}/#{session_of(other).id}" } }
      let(:unchanged_data) { -> { snapshot } }
    end
  end
end
