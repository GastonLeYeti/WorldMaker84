require "rails_helper"

# Acceptance (ticket "Accepter ou refuser une invitation nominative reçue"),
# criterion 1: only the invitee answers his invitation. Every other account,
# whatever its role around the party, gets the 404 of an unknown invitation and
# nothing changes. The contract is at the top of
# spec/support/invitation_response_helpers.rb.
RSpec.describe "Answering a nominative invitation: who may answer", type: :request do
  include AccountsHelpers
  include PartyInvitationHelpers
  include InvitationResponseHelpers

  let(:party) { create(:party, name: "Table A") }
  let(:other_party) { create(:party, name: "Table B") }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }
  let!(:other_table_player) { player_of(other_party) }
  let!(:other_table_gm) { gm_of(other_party) }
  let!(:stranger) { create(:user) }
  let!(:invitee) { create(:user) }
  let!(:invitation) { create(:party_invitation, party: party, creator: game_master, invited_user: invitee) }

  around { |example| with_forgery_protection { example.run } }

  def expect_untouched
    expect(invitation.reload).to be_pending
    expect(PartyMembership.where(party: party, user: [ invitee, stranger, other_table_player ]).count).to eq(0)
    expect(players_of(party).count).to eq(1)
  end

  %w[accept decline].each do |answer|
    describe "matrix of isolation on #{answer} (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
      define_method(:answer!) do |id = invitation.id, **options|
        public_send(:"#{answer}_invitation", id, **options)
      end

      it "Étant donné une invitation destinée au compte B, quand un visiteur tente de la #{answer}, " \
         "alors il est renvoyé à la connexion (ou 401) et rien ne change" do
        answer!(token: visitor_csrf_token)

        expect(response.status == 401 || response.redirect?).to be(true)
        expect(response.redirect? ? response.location : "").not_to include("/parties/#{party.id}")
        expect_untouched
      end

      {
        "un étranger" => :stranger,
        "un joueur d'une autre table" => :other_table_player,
        "un joueur de la partie" => :player,
        "le MJ de la partie (il gère l'invitation mais n'en est pas le destinataire)" => :game_master
      }.each do |label, account|
        it "Étant donné une invitation destinée au compte B, quand #{label} tente de la #{answer} " \
           "(identifiant forgé), alors la réponse est un 404 et aucune appartenance n'est créée" do
          sign_in_through_form(public_send(account))
          answer!

          expect(response).to have_http_status(:not_found)
          expect_untouched
        end
      end

      it "answers another account's invitation exactly like an unknown invitation (same 404, same body)" do
        sign_in_through_form(stranger)
        answer!
        foreign = comparable_response

        answer!(unknown_invitation_id)

        expect(foreign.first).to eq(404)
        expect(comparable_response).to eq(foreign)
        expect(response.body).not_to include("Table A")
        expect_untouched
      end

      it "ignores an invited_user_id or a party_id forged in the parameters" do
        sign_in_through_form(stranger)
        answer!(params: { invited_user_id: stranger.id, party_id: party.id, user_id: invitee.id })

        expect(response).to have_http_status(:not_found)
        expect_untouched
      end

      it "changes nothing without a valid CSRF token, even for the invitee" do
        sign_in_through_form(invitee)
        answer!(token: "forged")

        expect(response).not_to have_http_status(:success)
        expect_untouched
      end
    end
  end

  describe "list of received invitations" do
    it "sends a visitor to the sign-in page (or 401) without listing anything" do
      list_invitations

      expect(response.status == 401 || response.redirect?).to be(true)
      expect(response.body).not_to include("Table A")
    end

    it "shows each account its own pending nominative invitations only" do
      own_elsewhere = create(:party_invitation, party: other_party, creator: other_table_gm, invited_user: invitee)
      create(:party_invitation, party: other_party, creator: other_table_gm, invited_user: stranger)
      create(:party_invitation, :code, party: party, creator: game_master)

      sign_in_through_form(invitee)
      list_invitations

      expect(response).to have_http_status(:ok)
      expect(listed_invitation_ids).to contain_exactly(invitation.id, own_elsewhere.id)
    end

    it "lists nothing for the game master who sent the invitation (it is not addressed to him)" do
      sign_in_through_form(game_master)
      list_invitations

      expect(response).to have_http_status(:ok)
      expect(listed_invitation_ids).to be_empty
    end

    it "does not list accepted, declined or revoked invitations" do
      invitation.update!(state: state_key(/revoked|revoquee/))
      create(:party_invitation, :accepted, party: other_party, creator: other_table_gm, invited_user: invitee)
      create(:party_invitation, :declined, party: create(:party), invited_user: invitee)

      sign_in_through_form(invitee)
      list_invitations

      expect(listed_invitation_ids).to be_empty
    end
  end
end
