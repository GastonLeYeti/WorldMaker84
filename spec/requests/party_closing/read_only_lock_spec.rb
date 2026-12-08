require "rails_helper"

# Acceptance (ticket "Fermer une partie (MJ uniquement)"), criterion 7: once a
# party is closed, every mutation under /parties/:party_id is refused for the
# game master and the players, whatever the action does, while reads stay
# allowed. Demonstrated on a test-only controller whose actions mutate without
# any check of their own (spec/support/closed_party_probe_routes.rb): only the
# shared mechanism can refuse them.
RSpec.describe "Closed party: read-only lock on every mutation", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyClosingHelpers
  include ClosedPartyProbeRoutes

  let(:party) { ready_party }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }

  around { |example| with_forgery_protection { example.run } }

  before { define_closed_party_probe_routes }

  after { Rails.application.reload_routes! }

  def probe_path(suffix = "") = "/parties/#{party.id}/closed_party_probe#{suffix}"

  def mutate(verb)
    path = verb == :post ? probe_path : probe_path("/1")
    send(verb, path, headers: { "X-CSRF-Token" => page_csrf_token })
  end

  describe "while the party is open (control: the probe really mutates)" do
    %i[post patch put delete].each do |verb|
      it "lets the game master #{verb.upcase} through" do
        sign_in_through_form(game_master)
        before = probe_snapshot

        mutate(verb)

        expect(response).to have_http_status(:success)
        expect(probe_snapshot).not_to eq(before)
      end
    end
  end

  { "the game master" => :game_master, "a player" => :player }.each do |label, who|
    describe "once the party is closed, for #{label}" do
      before do
        close_directly(party)
        sign_in_through_form(public_send(who))
      end

      %i[post patch put delete].each do |verb|
        it "refuses #{verb.upcase} with a 4xx and modifies nothing in the database" do
          before = probe_snapshot

          mutate(verb)

          expect(response.status).to be_between(400, 499)
          expect(probe_snapshot).to eq(before)
        end
      end

      it "refuses the game master's attempt to rename the party, whatever the parameters" do
        patch probe_path("/1"), params: { party: { name: "Renamed" }, name: "Renamed" },
                                headers: { "X-CSRF-Token" => page_csrf_token }

        expect(response.status).to be_between(400, 499)
        expect(Party.find(party.id).name).to eq(PartyClosingHelpers::PARTY_NAME)
      end

      it "still serves a GET read of the party" do
        get probe_path("/1")

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("read #{party.id}")
      end
    end
  end

  describe "the lock concerns the closed party only" do
    it "lets a mutation through on another party that is still open" do
      other = ready_party(name: "La Citadelle")
      create(:party_membership, :game_master, party: other, user: game_master)
      close_directly(party)
      sign_in_through_form(game_master)

      patch "/parties/#{other.id}/closed_party_probe/1", headers: { "X-CSRF-Token" => page_csrf_token }

      expect(response).to have_http_status(:no_content)
      expect(Party.find(other.id).name).to eq("La Citadelle (renamed)")
    end
  end
end
