require "rails_helper"

# The « À faire » block of the dashboard lists the pending nominative
# invitations of the signed-in account, with the Accept and Decline actions, and
# never anything that belongs to another account or another party.
RSpec.describe "Dashboard invitations and isolation", type: :request do
  include AccountsHelpers
  include DashboardHelpers

  let!(:account) { dashboard_account("Gaston") }
  let!(:other_gm) { dashboard_account("Rhoswen") }
  let!(:stranger) { dashboard_account("Kaelen") }

  def todo_block = page_doc.at_css("aside.dashboard__todo")

  before { sign_in_dashboard(account) }

  describe "own pending invitation" do
    let!(:party) { led_by(other_gm, name: "Le Pacte du Sel") }
    let!(:invitation) { create(:party_invitation, party: party, creator: other_gm, invited_user: account) }

    it "is listed in the todo block with the readable identifier of the game master" do
      open_dashboard

      expect(todo_block.text).to include("Le Pacte du Sel")
      expect(todo_block.text).to include(other_gm.readable_id)
      expect(todo_block.text).to include("Rhoswen")
    end

    it "exposes neither the e-mail of the game master nor the one of the account" do
      open_dashboard

      expect(response.body).not_to include(other_gm.email)
      expect(response.body).not_to include(account.email)
    end

    it "posts the answers to the existing routes" do
      open_dashboard

      forms = todo_block.css("form").to_h { |form| [ form["action"], form ] }
      expect(forms.keys).to contain_exactly("/invitations/#{invitation.id}/accept", "/invitations/#{invitation.id}/decline")
      expect(forms.values.map { |form| form["method"] }).to all(eq("post"))
    end

    it "accepts the invitation from the dashboard" do
      post "/invitations/#{invitation.id}/accept"

      expect(party.role_of(account)).to eq("player")
    end

    it "no longer lists an answered invitation" do
      invitation.update!(state: :declined)
      open_dashboard

      expect(response.body).not_to include("/invitations/#{invitation.id}/")
      expect(response.body).not_to include("Le Pacte du Sel")
    end
  end

  describe "invitation addressed to another account" do
    let!(:party) { led_by(other_gm, name: "Le Pacte du Sel", id: 98_765_431) }
    let!(:invitation) { create(:party_invitation, party: party, creator: other_gm, invited_user: stranger) }

    it "leaves no trace in the page" do
      open_dashboard

      expect(response.body).not_to include("Le Pacte du Sel")
      expect(response.body).not_to include("/invitations/#{invitation.id}/")
      expect(todo_block.text).to include("Rien en attente")
    end

    it "ignores forged parameters naming the other account" do
      open_dashboard(user_id: stranger.id, invited_user_id: stranger.id)

      expect(response.body).not_to include("/invitations/#{invitation.id}/")
    end
  end

  describe "code invitation and revoked invitation" do
    let!(:party) { led_by(other_gm, name: "Le Pacte du Sel") }

    it "never lists a code invitation nor a revoked one" do
      create(:party_invitation, :code, party: party, creator: other_gm)
      create(:party_invitation, :revoked, party: party, creator: other_gm, invited_user: account)
      open_dashboard

      expect(response.body).not_to include("Le Pacte du Sel")
    end
  end

  describe "game session of a foreign party" do
    let!(:party) { led_by(other_gm, name: "Le Pacte du Sel") }
    let!(:_game_session) { create(:game_session, party: party, author: other_gm, location: GameSession.locations.keys.first) }

    it "never reaches the dashboard, even as next session" do
      led_by(account, name: "Les Cendres de Valmorne")
      open_dashboard

      expect(response.body).not_to include("Le Pacte du Sel")
      expect(response.body).not_to include("/parties/#{party.id}/")
    end

    it "does not become the next session either when the account has no session of its own" do
      open_dashboard

      expect(page_doc.css(".dashboard__tonight")).to be_empty
    end
  end

  describe "failed generation of a party the account does not lead" do
    let!(:led_foreign) { led_by(other_gm, name: "Le Pacte du Sel", state: :failed) }
    let!(:played_foreign) { played_by(stranger, name: "Les Tours de Brume", gm: other_gm, state: :failed) }

    it "does not show it in the todo block" do
      open_dashboard

      expect(response.body).not_to include("Le Pacte du Sel")
      expect(response.body).not_to include("Les Tours de Brume")
      expect(todo_block.text).not_to include("Génération en échec")
    end

    it "does not show a failed party the account only plays" do
      played_by(account, name: "La Chute des Brumes", gm: other_gm, state: :failed)
      open_dashboard

      expect(todo_block.text).not_to include("Génération en échec")
    end
  end
end
