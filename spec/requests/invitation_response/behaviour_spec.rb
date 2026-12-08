require "rails_helper"

# Acceptance (ticket "Accepter ou refuser une invitation nominative reçue"),
# criteria 2 to 5: acceptance, replay, refusal, revoked invitation, full party;
# plus closed party, existing membership and e-mail confidentiality. The
# contract is at the top of spec/support/invitation_response_helpers.rb.
RSpec.describe "Answering a nominative invitation: behaviour", type: :request do
  include AccountsHelpers
  include PartyInvitationHelpers
  include InvitationResponseHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let!(:game_master) { gm_of(party) }
  let!(:invitee) { create(:user) }
  let!(:invitation) { create(:party_invitation, party: party, creator: game_master, invited_user: invitee) }

  around { |example| with_forgery_protection { example.run } }

  before { sign_in_through_form(invitee) }

  def invitee_memberships = PartyMembership.where(party: party, user: invitee)

  describe "acceptance" do
    it "Étant donné une invitation en attente, quand l'invité l'accepte, alors il est membre avec le rôle joueur " \
       "et l'invitation est « acceptée »" do
      accept_invitation(invitation.id)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body.fetch("membership")).to include("party_id" => party.id, "role" => "player")
      expect(invitee_memberships.pluck(:role)).to eq([ "player" ])
      expect(invitation.reload.state).to eq(state_key(/accepted|acceptee/))
    end

    it "Étant donné une invitation en attente, quand l'invité l'accepte puis rejoue la même requête, alors il est " \
       "membre une seule fois et la seconde requête répond comme pour une invitation introuvable" do
      accept_invitation(invitation.id)
      accept_invitation(invitation.id)
      replay = comparable_response

      accept_invitation(unknown_invitation_id)

      expect(replay.first).to eq(404)
      expect(comparable_response).to eq(replay)
      expect(invitee_memberships.count).to eq(1)
      expect(invitation.reload.state).to eq(state_key(/accepted|acceptee/))
    end

    it "makes an accepted invitation impossible to decline afterwards (404, the membership stays)" do
      accept_invitation(invitation.id)
      decline_invitation(invitation.id)

      expect(response).to have_http_status(:not_found)
      expect(invitee_memberships.count).to eq(1)
      expect(invitation.reload.state).to eq(state_key(/accepted|acceptee/))
    end

    it "ignores a role forged in the parameters: the invitee always joins as a player" do
      accept_invitation(invitation.id, params: { role: "gm", membership: { role: "gm" } })

      expect(invitee_memberships.pluck(:role)).to eq([ "player" ])
      expect(PartyMembership.where(party: party, role: PartyMembership.roles.fetch("gm")).pluck(:user_id))
        .to eq([ game_master.id ])
    end

    it "removes the accepted invitation from the invitee's list" do
      accept_invitation(invitation.id)
      list_invitations

      expect(listed_invitation_ids).not_to include(invitation.id)
    end

    it "creates no second membership when the invitee already belongs to the party (no 5xx)" do
      create(:party_membership, :player, party: party, user: invitee)
      accept_invitation(invitation.id)

      expect(response.status).to be < 500
      expect(invitee_memberships.count).to eq(1)
    end
  end

  describe "refusal" do
    it "Étant donné une invitation en attente, quand l'invité la refuse, alors elle passe à « refusée », aucune " \
       "appartenance n'est créée et elle disparaît de sa liste" do
      decline_invitation(invitation.id)

      expect(response).to have_http_status(:success)
      expect(invitation.reload.state).to eq(state_key(/declined|refusee/))
      expect(invitee_memberships.count).to eq(0)

      list_invitations
      expect(listed_invitation_ids).not_to include(invitation.id)
    end

    it "makes a declined invitation impossible to accept afterwards (404, no membership)" do
      decline_invitation(invitation.id)
      accept_invitation(invitation.id)

      expect(response).to have_http_status(:not_found)
      expect(invitee_memberships.count).to eq(0)
      expect(invitation.reload.state).to eq(state_key(/declined|refusee/))
    end
  end

  describe "revoked invitation" do
    before { invitation.update!(state: state_key(/revoked|revoquee/)) }

    it "Étant donné une invitation révoquée par le MJ, quand l'invité tente de l'accepter, alors elle est " \
       "introuvable (404) et aucune appartenance n'est créée" do
      accept_invitation(invitation.id)
      revoked = comparable_response

      accept_invitation(unknown_invitation_id)

      expect(revoked.first).to eq(404)
      expect(comparable_response).to eq(revoked)
      expect(invitee_memberships.count).to eq(0)
      expect(invitation.reload.state).to eq(state_key(/revoked|revoquee/))
    end

    it "is just as unknown when the invitee tries to decline it" do
      decline_invitation(invitation.id)

      expect(response).to have_http_status(:not_found)
      expect(invitation.reload.state).to eq(state_key(/revoked|revoquee/))
    end
  end

  describe "full party (#{PartyMembership::MAX_PLAYERS} players at most)" do
    before { fill_party_with_players(party) }

    it "Étant donné une partie qui compte déjà 10 joueurs, quand un invité accepte son invitation, alors " \
       "l'acceptation est refusée avec un motif lisible, l'invitation reste en attente et aucune appartenance " \
       "n'est créée" do
      accept_invitation(invitation.id)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.fetch("error")).to eq(message(:party_full))
      expect(invitation.reload).to be_pending
      expect(invitee_memberships.count).to eq(0)
      expect(players_of(party).count).to eq(PartyMembership::MAX_PLAYERS)
    end

    it "lets the invitee accept once a seat is free again (the invitation stayed usable)" do
      accept_invitation(invitation.id)
      players_of(party).first.destroy!
      accept_invitation(invitation.id)

      expect(response).to have_http_status(:created)
      expect(invitee_memberships.count).to eq(1)
    end
  end

  describe "closed party" do
    before { party.update_columns(closed_at: Time.current) }

    it "refuses the acceptance of an invitation to a closed party: no membership, the invitation is not accepted" do
      accept_invitation(invitation.id)

      expect(response).not_to have_http_status(:success)
      expect(response.status).to be < 500
      expect(invitee_memberships.count).to eq(0)
      expect(invitation.reload.state).not_to eq(state_key(/accepted|acceptee/))
    end
  end

  describe "e-mail confidentiality" do
    let!(:fellow) { player_of(party) }

    it "never shows an e-mail address in the list of received invitations, whose entries are whitelisted" do
      list_invitations

      expect(response.body).not_to include(invitee.email, game_master.email, fellow.email)
      response.parsed_body.fetch("invitations").each do |entry|
        expect(entry.keys - InvitationResponseHelpers::ALLOWED_INVITATION_KEYS).to be_empty
        expect(entry.fetch("party", {}).keys - InvitationResponseHelpers::ALLOWED_PARTY_KEYS).to be_empty
        expect(entry.fetch("inviter", {}).keys - InvitationResponseHelpers::ALLOWED_INVITER_KEYS).to be_empty
      end
    end

    it "never shows an e-mail address in the answer to an acceptance or a refusal" do
      elsewhere = create(:party, :ready)
      other = create(:party_invitation, party: elsewhere, creator: gm_of(elsewhere), invited_user: invitee)
      decline_invitation(other.id)
      expect(response).to have_http_status(:success)
      declined_body = response.body

      accept_invitation(invitation.id)
      expect(response).to have_http_status(:created)

      [ declined_body, response.body ].each do |body|
        expect(body).not_to include(invitee.email, other.creator.email, game_master.email, fellow.email)
      end
    end
  end
end
