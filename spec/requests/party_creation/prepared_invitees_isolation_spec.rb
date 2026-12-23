require "rails_helper"

# Acceptance (ticket "Liste d'invités préparée"), criterion 2: the matrix of
# isolation on the read and on the removal of the prepared guest list. The
# contract is described at the top of spec/support/prepared_invitees_helpers.rb.
RSpec.describe "Prepared guest list of a party: isolation", type: :request do
  describe "matrix of isolation on the read (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :get }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { "/parties/#{party.id}/prepared_invitees" } }
    end
  end

  describe "matrix of isolation on the removal" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :delete }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { "/parties/#{party.id}/prepared_invitees?readable_id=%23ZZZ-0000" } }
      let(:unchanged_data) { -> { [ Party.count, PartyInvitation.count ] } }
    end
  end
end
